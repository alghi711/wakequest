package com.wakequest.wakequest

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaPlayer
import android.media.Ringtone
import android.media.RingtoneManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.os.VibrationAttributes
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import androidx.core.app.NotificationCompat
import androidx.core.app.ServiceCompat

class AlarmForegroundService : Service() {
    companion object {
        const val CHANNEL_ID = "wakequest_alarm_channel"
        const val ACTION_OPEN_ALARM_SCREEN = "com.wakequest.wakequest.OPEN_ALARM_SCREEN"
        const val EXTRA_FULL_SCREEN_GRANTED = "full_screen_granted"
        private const val NOTIFICATION_ID = 41001
        private const val WAKELOCK_TIMEOUT_MS = 10 * 60 * 1000L
        private const val ACTIVE_PREFS = "wakequest_active_ring"

        @Volatile
        private var runningInstance: AlarmForegroundService? = null

        @Volatile
        private var currentVibrationPattern: String = "OFF"

        @Volatile
        private var isVibratingNow: Boolean = false

        fun resolveVibrationTimings(patternCode: String): LongArray? {
            return when (patternCode.trim().uppercase()) {
                "OFF" -> null
                "HEARTBEAT" -> longArrayOf(0, 200, 150, 200, 700)
                "STRONG" -> longArrayOf(0, 800, 300)
                "PULSE" -> longArrayOf(0, 250, 250, 250, 500)
                else -> longArrayOf(0, 500, 500)
            }
        }

        private fun getSystemVibrator(context: Context): Vibrator? {
            return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                val vm = context.getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as? VibratorManager
                vm?.defaultVibrator
            } else {
                @Suppress("DEPRECATION")
                context.getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
            }
        }

        fun startVibrationCompat(context: Context, patternCode: String, repeat: Boolean = true): Boolean {
            val normalized = patternCode.trim().uppercase()
            val timings = resolveVibrationTimings(normalized)
            if (timings == null) {
                stopVibrationCompat(context)
                return false
            }
            val vib = getSystemVibrator(context) ?: return false
            if (!vib.hasVibrator()) return false
            val repeatIndex = if (repeat) 0 else -1
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                val effect = VibrationEffect.createWaveform(timings, repeatIndex)
                val attrs = VibrationAttributes.Builder()
                    .setUsage(VibrationAttributes.USAGE_ALARM)
                    .build()
                vib.vibrate(effect, attrs)
            } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                vib.vibrate(VibrationEffect.createWaveform(timings, repeatIndex))
            } else {
                @Suppress("DEPRECATION")
                vib.vibrate(timings, repeatIndex)
            }
            currentVibrationPattern = normalized
            isVibratingNow = repeat
            return true
        }

        fun stopVibrationCompat(context: Context): Boolean {
            runningInstance?.vibrator?.cancel()
            getSystemVibrator(context)?.cancel()
            currentVibrationPattern = "OFF"
            isVibratingNow = false
            return true
        }

        fun getVibrationStatus(): Map<String, Any> {
            return mapOf(
                "isVibrating" to isVibratingNow,
                "pattern" to currentVibrationPattern
            )
        }

        fun getGentleWakeStatus(): Map<String, Any> {
            val instance = runningInstance
            return mapOf(
                "active" to (instance != null),
                "gentleWakeEnabled" to (instance?.gentleWakeEnabled ?: false),
                "currentVolumePercent" to (instance?.currentVolumePercent ?: 0),
                "startVolumePercent" to (instance?.startVolumePercent ?: 20),
                "maxSafeVolumePercent" to (instance?.maxSafeVolumePercent ?: 80),
                "paused" to (instance?.rampPaused ?: false)
            )
        }

        fun setGentleWakePaused(paused: Boolean): Boolean {
            val instance = runningInstance ?: return false
            instance.setRampPaused(paused)
            return true
        }

        fun getForegroundStatus(context: Context): Map<String, Any?> {
            val prefs = context.getSharedPreferences(ACTIVE_PREFS, Context.MODE_PRIVATE)
            val activeId = prefs.getInt("active_alarm_id", -1)
            val label = prefs.getString("active_alarm_label", null)
            val startedAt = prefs.getLong("active_started_at_millis", -1L)
            val instance = runningInstance
            return mapOf(
                "isRunning" to (instance != null || activeId > 0),
                "activeAlarmId" to if (activeId > 0) activeId else null,
                "activeLabel" to label,
                "wakeLockHeld" to (instance?.isWakeLockHeld() ?: false),
                "startedAtMillis" to if (startedAt > 0L) startedAt else null
            )
        }

        fun canUseFullScreenIntent(context: Context): Boolean {
            val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                nm.canUseFullScreenIntent()
            } else {
                true
            }
        }

        fun recordEmergencyStopEvent(context: Context, alarmId: Int) {
            val prefs = context.getSharedPreferences(ACTIVE_PREFS, Context.MODE_PRIVATE)
            prefs.edit()
                .putInt("last_emergency_alarm_id", alarmId)
                .putLong("last_emergency_at_millis", System.currentTimeMillis())
                .remove("active_alarm_id")
                .remove("active_alarm_label")
                .apply()
        }

        fun consumeEmergencyStopEvent(context: Context): Map<String, Any>? {
            val prefs = context.getSharedPreferences(ACTIVE_PREFS, Context.MODE_PRIVATE)
            val alarmId = prefs.getInt("last_emergency_alarm_id", -1)
            val atMillis = prefs.getLong("last_emergency_at_millis", -1L)
            if (alarmId <= 0 || atMillis <= 0L) return null
            prefs.edit()
                .remove("last_emergency_alarm_id")
                .remove("last_emergency_at_millis")
                .apply()
            return mapOf(
                "alarmId" to alarmId,
                "stoppedAtMillis" to atMillis
            )
        }
    }

    private var wakeLock: PowerManager.WakeLock? = null
    private var vibrator: Vibrator? = null
    private var mediaPlayer: MediaPlayer? = null
    private var fallbackRingtone: Ringtone? = null
    private var audioFocusRequest: AudioFocusRequest? = null
    private var gentleWakeEnabled: Boolean = true
    private var startVolumePercent: Int = 20
    private var maxSafeVolumePercent: Int = 80
    private var currentVolumePercent: Int = 20
    private var rampPaused: Boolean = false
    private val mainHandler = Handler(Looper.getMainLooper())
    private val gentleWakeRampRunnable = object : Runnable {
        override fun run() {
            if (!gentleWakeEnabled || rampPaused) return
            if (currentVolumePercent < maxSafeVolumePercent) {
                currentVolumePercent = (currentVolumePercent + 5).coerceAtMost(maxSafeVolumePercent)
                applySafePlayerVolume(currentVolumePercent)
                if (currentVolumePercent < maxSafeVolumePercent) {
                    mainHandler.postDelayed(this, 3000L)
                }
            }
        }
    }
    private val watchdogStopRunnable = Runnable {
        stopRinging()
        clearActiveState()
        stopSelf()
    }

    fun isWakeLockHeld(): Boolean = wakeLock?.isHeld == true

    fun setRampPaused(paused: Boolean) {
        rampPaused = paused
        mainHandler.removeCallbacks(gentleWakeRampRunnable)
        if (!paused && gentleWakeEnabled && currentVolumePercent < maxSafeVolumePercent) {
            mainHandler.postDelayed(gentleWakeRampRunnable, 3000L)
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val action = intent?.action
        val alarmId = intent?.getIntExtra(AlarmScheduler.EXTRA_ALARM_ID, -1) ?: -1

        if (action == AlarmScheduler.ACTION_EMERGENCY_STOP || action == AlarmScheduler.ACTION_STOP_ALARM) {
            if (action == AlarmScheduler.ACTION_EMERGENCY_STOP && alarmId > 0) {
                recordEmergencyStopEvent(applicationContext, alarmId)
            } else {
                clearActiveState()
            }
            stopRinging()
            stopSelf()
            return START_NOT_STICKY
        }

        val label = intent?.getStringExtra(AlarmScheduler.EXTRA_ALARM_LABEL)
            ?.takeIf { it.isNotBlank() } ?: "WakeQuest Alarm"
        val vibrationPattern = intent?.getStringExtra(AlarmScheduler.EXTRA_VIBRATION_PATTERN)
            ?: "STANDARD"
        val soundSource = intent?.getStringExtra(AlarmScheduler.EXTRA_SOUND_SOURCE) ?: "BUNDLED"
        val soundUri = intent?.getStringExtra(AlarmScheduler.EXTRA_SOUND_URI) ?: "sunrise_chime"
        gentleWakeEnabled = intent?.getBooleanExtra(AlarmScheduler.EXTRA_GENTLE_WAKE, true) ?: true
        val rawMax = intent?.getIntExtra(AlarmScheduler.EXTRA_VOLUME_MAX, 80) ?: 80
        val rawStart = intent?.getIntExtra(AlarmScheduler.EXTRA_VOLUME_START, 20) ?: 20
        maxSafeVolumePercent = rawMax.coerceIn(10, 95)
        startVolumePercent = rawStart.coerceIn(5, maxSafeVolumePercent)
        currentVolumePercent = if (gentleWakeEnabled) startVolumePercent else maxSafeVolumePercent
        rampPaused = false

        runningInstance = this
        val fullScreenAllowed = canUseFullScreenIntent(applicationContext)
        persistActiveState(alarmId, label, fullScreenAllowed)

        ensureNotificationChannel()
        acquireWakeLock()
        val notification = buildAlarmNotification(alarmId, label, fullScreenAllowed)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            ServiceCompat.startForeground(
                this,
                NOTIFICATION_ID,
                notification,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK
            )
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }
        startAlarmAudioWithGentleWake(soundSource, soundUri)
        startVibration(vibrationPattern)

        // Immediately notify active MainActivity (foreground / unlocked screen)
        // and launch the alarm activity safely when permitted by Android.
        MainActivity.notifyAlarmTriggeredFromService(alarmId, label, fullScreenAllowed)
        if (fullScreenAllowed) {
            runCatching {
                val launchIntent = Intent(this, MainActivity::class.java)
                launchIntent.action = ACTION_OPEN_ALARM_SCREEN
                launchIntent.flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP
                launchIntent.putExtra(AlarmScheduler.EXTRA_ALARM_ID, alarmId)
                launchIntent.putExtra(AlarmScheduler.EXTRA_ALARM_LABEL, label)
                launchIntent.putExtra(EXTRA_FULL_SCREEN_GRANTED, true)
                startActivity(launchIntent)
            }
        }

        // Bounded safety watchdog ensures WakeLock/service never runs indefinitely
        mainHandler.removeCallbacks(watchdogStopRunnable)
        mainHandler.postDelayed(watchdogStopRunnable, WAKELOCK_TIMEOUT_MS)

        return START_STICKY
    }

    override fun onDestroy() {
        mainHandler.removeCallbacks(watchdogStopRunnable)
        stopRinging()
        clearActiveState()
        if (runningInstance === this) {
            runningInstance = null
        }
        super.onDestroy()
    }

    private fun persistActiveState(alarmId: Int, label: String, fullScreenAllowed: Boolean) {
        val prefs = getSharedPreferences(ACTIVE_PREFS, Context.MODE_PRIVATE)
        prefs.edit()
            .putInt("active_alarm_id", alarmId)
            .putString("active_alarm_label", label)
            .putBoolean("active_full_screen_allowed", fullScreenAllowed)
            .putLong("active_started_at_millis", System.currentTimeMillis())
            .apply()
    }

    private fun clearActiveState() {
        val prefs = getSharedPreferences(ACTIVE_PREFS, Context.MODE_PRIVATE)
        prefs.edit()
            .remove("active_alarm_id")
            .remove("active_alarm_label")
            .remove("active_full_screen_allowed")
            .remove("active_started_at_millis")
            .apply()
    }

    private fun ensureNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            val existing = nm.getNotificationChannel(CHANNEL_ID)
            if (existing == null) {
                val channel = NotificationChannel(
                    CHANNEL_ID,
                    "WakeQuest Alarm",
                    NotificationManager.IMPORTANCE_HIGH
                ).apply {
                    description = "Notifikasi layar penuh saat alarm WakeQuest berbunyi"
                    lockscreenVisibility = Notification.VISIBILITY_PUBLIC
                    enableVibration(false)
                    setSound(null, null)
                    setBypassDnd(true)
                }
                nm.createNotificationChannel(channel)
            }
        }
    }

    private fun buildAlarmNotification(
        alarmId: Int,
        label: String,
        fullScreenAllowed: Boolean
    ): Notification {
        val fullScreenIntent = Intent(this, MainActivity::class.java).apply {
            action = ACTION_OPEN_ALARM_SCREEN
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                Intent.FLAG_ACTIVITY_CLEAR_TOP or
                Intent.FLAG_ACTIVITY_SINGLE_TOP
            putExtra(AlarmScheduler.EXTRA_ALARM_ID, alarmId)
            putExtra(AlarmScheduler.EXTRA_ALARM_LABEL, label)
            putExtra(EXTRA_FULL_SCREEN_GRANTED, fullScreenAllowed)
        }
        val fullScreenPendingIntent = PendingIntent.getActivity(
            this,
            alarmId,
            fullScreenIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val emergencyStopIntent = Intent(this, AlarmReceiver::class.java).apply {
            action = AlarmScheduler.ACTION_EMERGENCY_STOP
            putExtra(AlarmScheduler.EXTRA_ALARM_ID, alarmId)
        }
        val emergencyPendingIntent = PendingIntent.getBroadcast(
            this,
            alarmId + 900_000,
            emergencyStopIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val builder = NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(android.R.drawable.ic_lock_idle_alarm)
            .setContentTitle(label)
            .setContentText(
                if (fullScreenAllowed) {
                    "Ketuk untuk membuka tantangan atau tekan Hentikan Darurat."
                } else {
                    "Mode notifikasi prioritas · Ketuk untuk buka atau Hentikan Darurat."
                }
            )
            .setPriority(NotificationCompat.PRIORITY_MAX)
            .setCategory(NotificationCompat.CATEGORY_ALARM)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setOngoing(true)
            .setAutoCancel(false)
            .setContentIntent(fullScreenPendingIntent)
            .addAction(
                android.R.drawable.ic_lock_idle_alarm,
                "Buka Alarm",
                fullScreenPendingIntent
            )
            .addAction(
                android.R.drawable.ic_menu_close_clear_cancel,
                "Hentikan Darurat",
                emergencyPendingIntent
            )

        if (fullScreenAllowed) {
            builder.setFullScreenIntent(fullScreenPendingIntent, true)
        }

        return builder.build()
    }

    private fun acquireWakeLock() {
        val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
        if (wakeLock == null) {
            wakeLock = pm.newWakeLock(
                PowerManager.PARTIAL_WAKE_LOCK,
                "wakequest:AlarmWakeLock"
            ).apply {
                setReferenceCounted(false)
            }
        }
        if (wakeLock?.isHeld == false) {
            wakeLock?.acquire(WAKELOCK_TIMEOUT_MS)
        }
    }

    private fun startVibration(patternCode: String) {
        vibrator = getSystemVibrator(applicationContext)
        startVibrationCompat(applicationContext, patternCode, repeat = true)
    }

    private fun startAlarmAudioWithGentleWake(soundSource: String, soundUri: String) {
        stopAudioPlayer()
        requestAlarmAudioFocus()

        val candidates = mutableListOf<Uri>()
        if (soundSource == "CUSTOM" && soundUri.isNotBlank()) {
            runCatching { Uri.parse(soundUri) }.getOrNull()?.let { candidates.add(it) }
        }
        RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)?.let { candidates.add(it) }
        RingtoneManager.getDefaultUri(RingtoneManager.TYPE_RINGTONE)?.let { candidates.add(it) }
        RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)?.let { candidates.add(it) }
        if (candidates.isEmpty()) return

        var started = false
        for (uri in candidates) {
            try {
                val player = MediaPlayer().apply {
                    setAudioAttributes(
                        AudioAttributes.Builder()
                            .setUsage(AudioAttributes.USAGE_ALARM)
                            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                            .build()
                    )
                    setDataSource(applicationContext, uri)
                    isLooping = true
                    prepare()
                }
                mediaPlayer = player
                applySafePlayerVolume(currentVolumePercent)
                player.start()
                started = true
                break
            } catch (_: Exception) {
                runCatching { mediaPlayer?.release() }
                mediaPlayer = null
            }
        }

        if (started) {
            if (gentleWakeEnabled && currentVolumePercent < maxSafeVolumePercent) {
                mainHandler.removeCallbacks(gentleWakeRampRunnable)
                mainHandler.postDelayed(gentleWakeRampRunnable, 3000L)
            }
            return
        }

        // OEM fallback: use Android Ringtone API on ALARM stream if MediaPlayer failed
        for (uri in candidates) {
            val ringtone = runCatching { RingtoneManager.getRingtone(applicationContext, uri) }
                .getOrNull() ?: continue
            runCatching {
                ringtone.audioAttributes = AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_ALARM)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build()
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                    ringtone.isLooping = true
                }
                ringtone.play()
                fallbackRingtone = ringtone
                return
            }
        }
    }

    private fun requestAlarmAudioFocus() {
        val am = getSystemService(Context.AUDIO_SERVICE) as? AudioManager ?: return
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val request = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
                .setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_ALARM)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                        .build()
                )
                .setAcceptsDelayedFocusGain(false)
                .build()
            audioFocusRequest = request
            runCatching { am.requestAudioFocus(request) }
        } else {
            @Suppress("DEPRECATION")
            runCatching {
                am.requestAudioFocus(
                    null,
                    AudioManager.STREAM_ALARM,
                    AudioManager.AUDIOFOCUS_GAIN_TRANSIENT
                )
            }
        }
    }

    private fun abandonAlarmAudioFocus() {
        val am = getSystemService(Context.AUDIO_SERVICE) as? AudioManager ?: return
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            audioFocusRequest?.let { req ->
                runCatching { am.abandonAudioFocusRequest(req) }
            }
            audioFocusRequest = null
        } else {
            @Suppress("DEPRECATION")
            runCatching { am.abandonAudioFocus(null) }
        }
    }

    private fun applySafePlayerVolume(percent: Int) {
        val safePercent = percent.coerceIn(5, maxSafeVolumePercent)
        val normalized = (safePercent / 100.0f).coerceIn(0.05f, 0.95f)
        mediaPlayer?.setVolume(normalized, normalized)
    }

    private fun stopAudioPlayer() {
        mainHandler.removeCallbacks(gentleWakeRampRunnable)
        runCatching {
            mediaPlayer?.let { player ->
                if (player.isPlaying) {
                    player.stop()
                }
                player.release()
            }
        }
        mediaPlayer = null
        runCatching {
            fallbackRingtone?.let { ringtone ->
                if (ringtone.isPlaying) {
                    ringtone.stop()
                }
            }
        }
        fallbackRingtone = null
        abandonAlarmAudioFocus()
    }

    private fun stopRinging() {
        stopAudioPlayer()
        stopVibrationCompat(applicationContext)
        if (wakeLock?.isHeld == true) {
            wakeLock?.release()
        }
    }
}
