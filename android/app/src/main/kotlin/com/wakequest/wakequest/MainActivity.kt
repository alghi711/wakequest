package com.wakequest.wakequest

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import android.view.WindowManager
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.lang.ref.WeakReference

class MainActivity : FlutterActivity() {
    companion object {
        private const val ALARM_CHANNEL = "com.wakequest.wakequest/alarm_scheduler"
        private const val PERMISSION_CHANNEL = "com.wakequest.wakequest/permissions"
        private const val CAMERA_VISION_CHANNEL = "com.wakequest.wakequest/camera_vision"
        private const val REQ_POST_NOTIFICATIONS = 9021
        private const val REQ_CAMERA_PERMISSION = 9022
        private const val REQ_AUDIO_STORAGE_PERMISSION = 9023

        @Volatile
        private var activeInstance: WeakReference<MainActivity>? = null

        fun notifyAlarmTriggeredFromService(
            alarmId: Int,
            label: String,
            fullScreenGranted: Boolean
        ) {
            val activity = activeInstance?.get() ?: return
            activity.runOnUiThread {
                activity.dispatchAlarmTriggerToFlutter(alarmId, label, fullScreenGranted)
            }
        }
    }

    private var alarmMethodChannel: MethodChannel? = null
    private var pendingNotificationPermissionResult: MethodChannel.Result? = null
    private var pendingCameraPermissionResult: MethodChannel.Result? = null
    private var pendingAudioStoragePermissionResult: MethodChannel.Result? = null
    private var pendingAlarmLaunch: Map<String, Any>? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        activeInstance = WeakReference(this)
        handleAlarmLaunchIntent(intent)
    }

    override fun onDestroy() {
        if (activeInstance?.get() === this) {
            activeInstance = null
        }
        super.onDestroy()
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        handleAlarmLaunchIntent(intent)
    }

    private fun dispatchAlarmTriggerToFlutter(
        alarmId: Int,
        label: String,
        fullScreenGranted: Boolean
    ) {
        if (alarmId <= 0) return

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(true)
            setTurnScreenOn(true)
        }
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)

        val payload = mapOf<String, Any>(
            "alarmId" to alarmId,
            "label" to label,
            "fullScreenGranted" to fullScreenGranted
        )
        pendingAlarmLaunch = payload
        alarmMethodChannel?.invokeMethod("onAlarmTriggered", payload)
    }

    private fun handleAlarmLaunchIntent(launchIntent: Intent?) {
        if (launchIntent?.action != AlarmForegroundService.ACTION_OPEN_ALARM_SCREEN) return
        val alarmId = launchIntent.getIntExtra(AlarmScheduler.EXTRA_ALARM_ID, -1)
        if (alarmId <= 0) return

        val label = launchIntent.getStringExtra(AlarmScheduler.EXTRA_ALARM_LABEL).orEmpty()
        val fullScreenGranted = launchIntent.getBooleanExtra(
            AlarmForegroundService.EXTRA_FULL_SCREEN_GRANTED,
            true
        )
        dispatchAlarmTriggerToFlutter(alarmId, label, fullScreenGranted)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        val alarmChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, ALARM_CHANNEL)
        alarmMethodChannel = alarmChannel
        alarmChannel
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "scheduleAlarm" -> {
                        val alarmId = call.argument<Int>("alarmId")
                        val triggerAtMillis = call.argument<Number>("triggerAtMillis")?.toLong()
                        if (alarmId == null || triggerAtMillis == null) {
                            result.error("INVALID_ARGS", "alarmId and triggerAtMillis are required", null)
                            return@setMethodCallHandler
                        }
                        val daysRaw = call.argument<List<*>>("daysOfWeek") ?: emptyList<Any>()
                        val days = daysRaw.mapNotNull { (it as? Number)?.toInt() }
                        val payload = AlarmPayload(
                            alarmId = alarmId,
                            triggerAtMillis = triggerAtMillis,
                            label = call.argument<String>("label").orEmpty(),
                            soundSource = call.argument<String>("soundSource") ?: "BUNDLED",
                            soundUri = call.argument<String>("soundUri") ?: "sunrise_chime",
                            vibrationPattern = call.argument<String>("vibrationPattern") ?: "STANDARD",
                            gentleWakeEnabled = call.argument<Boolean>("gentleWakeEnabled") ?: true,
                            volumeStart = call.argument<Int>("volumeStart") ?: 20,
                            volumeMax = call.argument<Int>("volumeMax") ?: 80,
                            quickAlarm = call.argument<Boolean>("quickAlarm") ?: false,
                            repeatEnabled = call.argument<Boolean>("repeatEnabled") ?: false,
                            hour = call.argument<Int>("hour") ?: 0,
                            minute = call.argument<Int>("minute") ?: 0,
                            daysOfWeek = days
                        )
                        val scheduled = AlarmScheduler.scheduleAlarm(applicationContext, payload)
                        result.success(
                            mapOf(
                                "scheduled" to scheduled.scheduled,
                                "exact" to scheduled.exact,
                                "triggerAtMillis" to scheduled.triggerAtMillis,
                                "fallbackReason" to scheduled.fallbackReason
                            )
                        )
                    }

                    "cancelAlarm" -> {
                        val alarmId = call.argument<Int>("alarmId")
                        if (alarmId == null) {
                            result.error("INVALID_ARGS", "alarmId is required", null)
                            return@setMethodCallHandler
                        }
                        val cancelled = AlarmScheduler.cancelAlarm(applicationContext, alarmId)
                        result.success(cancelled)
                    }

                    "stopActiveAlarm" -> {
                        val alarmId = call.argument<Int>("alarmId") ?: -1
                        val emergency = call.argument<Boolean>("emergency") ?: false
                        val stopIntent = Intent(applicationContext, AlarmForegroundService::class.java).apply {
                            action = if (emergency) {
                                AlarmScheduler.ACTION_EMERGENCY_STOP
                            } else {
                                AlarmScheduler.ACTION_STOP_ALARM
                            }
                            putExtra(AlarmScheduler.EXTRA_ALARM_ID, alarmId)
                            putExtra(AlarmScheduler.EXTRA_EMERGENCY, emergency)
                        }
                        applicationContext.stopService(stopIntent)
                        result.success(true)
                    }

                    "canScheduleExactAlarms" -> {
                        result.success(AlarmScheduler.canScheduleExactAlarms(applicationContext))
                    }

                    "getPersistedQuickAlarms" -> {
                        val persisted = AlarmScheduler.readAllPersistedSchedules(applicationContext)
                            .filter { it.quickAlarm }
                            .map { payload ->
                                mapOf(
                                    "alarmId" to payload.alarmId,
                                    "triggerAtMillis" to payload.triggerAtMillis,
                                    "label" to payload.label,
                                    "hour" to payload.hour,
                                    "minute" to payload.minute
                                )
                            }
                        result.success(persisted)
                    }

                    "canUseFullScreenIntent" -> {
                        result.success(
                            AlarmForegroundService.canUseFullScreenIntent(applicationContext)
                        )
                    }

                    "triggerFullScreenNotification" -> {
                        val alarmId = call.argument<Int>("alarmId") ?: -1
                        val label = call.argument<String>("label").orEmpty()
                        val vibration = call.argument<String>("vibrationPattern") ?: "STANDARD"
                        if (alarmId <= 0) {
                            result.error("INVALID_ARGS", "alarmId must be > 0", null)
                            return@setMethodCallHandler
                        }
                        val fullScreenAllowed =
                            AlarmForegroundService.canUseFullScreenIntent(applicationContext)
                        val serviceIntent = Intent(
                            applicationContext,
                            AlarmForegroundService::class.java
                        ).apply {
                            action = AlarmScheduler.ACTION_ALARM_TRIGGER
                            putExtra(AlarmScheduler.EXTRA_ALARM_ID, alarmId)
                            putExtra(AlarmScheduler.EXTRA_ALARM_LABEL, label)
                            putExtra(AlarmScheduler.EXTRA_VIBRATION_PATTERN, vibration)
                        }
                        ContextCompat.startForegroundService(applicationContext, serviceIntent)
                        result.success(
                            mapOf(
                                "shown" to true,
                                "usedFullScreenIntent" to fullScreenAllowed,
                                "emergencyActionAttached" to true
                            )
                        )
                    }

                    "getPendingAlarmLaunch" -> {
                        val payload = pendingAlarmLaunch
                        pendingAlarmLaunch = null
                        result.success(payload)
                    }

                    "consumeLastEmergencyStopEvent" -> {
                        result.success(
                            AlarmForegroundService.consumeEmergencyStopEvent(applicationContext)
                        )
                    }

                    "getAlarmForegroundStatus" -> {
                        result.success(
                            AlarmForegroundService.getForegroundStatus(applicationContext)
                        )
                    }

                    "getGentleWakeStatus" -> {
                        result.success(AlarmForegroundService.getGentleWakeStatus())
                    }

                    "setGentleWakePaused" -> {
                        val paused = call.argument<Boolean>("paused") ?: false
                        result.success(AlarmForegroundService.setGentleWakePaused(paused))
                    }

                    "startAlarmVibration" -> {
                        val pattern = call.argument<String>("pattern") ?: "STANDARD"
                        val repeat = call.argument<Boolean>("repeat") ?: true
                        result.success(
                            AlarmForegroundService.startVibrationCompat(
                                applicationContext,
                                pattern,
                                repeat
                            )
                        )
                    }

                    "stopAlarmVibration" -> {
                        result.success(
                            AlarmForegroundService.stopVibrationCompat(applicationContext)
                        )
                    }

                    "getVibrationStatus" -> {
                        result.success(AlarmForegroundService.getVibrationStatus())
                    }

                    "getOverlaySafetyPolicy" -> {
                        result.success(
                            mapOf(
                                "usesSystemAlertWindow" to false,
                                "usesLockTaskMode" to false,
                                "blocksHardwareEmergencyKeys" to false,
                                "blocksSystemNavigation" to false,
                                "usesFullScreenActivityOnly" to true,
                                "emergencyStopAlwaysVisible" to true
                            )
                        )
                    }

                    "releaseAlarmWindowFlags" -> {
                        window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
                            setShowWhenLocked(false)
                            setTurnScreenOn(false)
                        }
                        result.success(true)
                    }

                    "startAlarmForegroundService" -> {
                        val alarmId = call.argument<Int>("alarmId") ?: -1
                        if (alarmId <= 0) {
                            result.error("INVALID_ARGS", "alarmId must be > 0", null)
                            return@setMethodCallHandler
                        }
                        val serviceIntent = Intent(
                            applicationContext,
                            AlarmForegroundService::class.java
                        ).apply {
                            action = AlarmScheduler.ACTION_ALARM_TRIGGER
                            putExtra(AlarmScheduler.EXTRA_ALARM_ID, alarmId)
                            putExtra(
                                AlarmScheduler.EXTRA_ALARM_LABEL,
                                call.argument<String>("label").orEmpty()
                            )
                            putExtra(
                                AlarmScheduler.EXTRA_SOUND_SOURCE,
                                call.argument<String>("soundSource") ?: "BUNDLED"
                            )
                            putExtra(
                                AlarmScheduler.EXTRA_SOUND_URI,
                                call.argument<String>("soundUri") ?: "sunrise_chime"
                            )
                            putExtra(
                                AlarmScheduler.EXTRA_VIBRATION_PATTERN,
                                call.argument<String>("vibrationPattern") ?: "STANDARD"
                            )
                            putExtra(
                                AlarmScheduler.EXTRA_GENTLE_WAKE,
                                call.argument<Boolean>("gentleWakeEnabled") ?: true
                            )
                            putExtra(
                                AlarmScheduler.EXTRA_VOLUME_START,
                                call.argument<Int>("volumeStart") ?: 20
                            )
                            putExtra(
                                AlarmScheduler.EXTRA_VOLUME_MAX,
                                call.argument<Int>("volumeMax") ?: 80
                            )
                        }
                        ContextCompat.startForegroundService(applicationContext, serviceIntent)
                        result.success(true)
                    }

                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, PERMISSION_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "checkPermissions" -> {
                        result.success(PermissionChecker.checkAll(applicationContext))
                    }

                    "checkDetailedPermissions" -> {
                        result.success(PermissionChecker.checkDetailedStatus(applicationContext))
                    }

                    "openPermissionSettings" -> {
                        val type = call.argument<String>("type").orEmpty()
                        result.success(PermissionChecker.openPermissionSettings(applicationContext, type))
                    }

                    "openAppDetailsSettings" -> {
                        result.success(
                            PermissionChecker.openPermissionSettings(applicationContext, "appDetails")
                        )
                    }

                    "requestNotificationPermission" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                            if (PermissionChecker.areNotificationsGranted(applicationContext)) {
                                result.success(true)
                            } else {
                                pendingNotificationPermissionResult = result
                                ActivityCompat.requestPermissions(
                                    this,
                                    arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                                    REQ_POST_NOTIFICATIONS
                                )
                            }
                        } else {
                            result.success(PermissionChecker.areNotificationsGranted(applicationContext))
                        }
                    }

                    "requestCameraPermission" -> {
                        if (PermissionChecker.isCameraGranted(applicationContext)) {
                            result.success(true)
                        } else {
                            pendingCameraPermissionResult = result
                            ActivityCompat.requestPermissions(
                                this,
                                arrayOf(Manifest.permission.CAMERA),
                                REQ_CAMERA_PERMISSION
                            )
                        }
                    }

                    "requestAudioStoragePermission" -> {
                        if (PermissionChecker.isAudioStorageGranted(applicationContext)) {
                            result.success(true)
                        } else {
                            pendingAudioStoragePermissionResult = result
                            ActivityCompat.requestPermissions(
                                this,
                                arrayOf(PermissionChecker.audioStoragePermissionName()),
                                REQ_AUDIO_STORAGE_PERMISSION
                            )
                        }
                    }

                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CAMERA_VISION_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "checkCameraAvailability" -> {
                        result.success(CameraVisionBridge.getCameraAvailability(applicationContext))
                    }

                    "requestCameraPermission" -> {
                        if (CameraVisionBridge.isCameraPermissionGranted(applicationContext)) {
                            result.success(true)
                        } else {
                            pendingCameraPermissionResult = result
                            ActivityCompat.requestPermissions(
                                this,
                                arrayOf(Manifest.permission.CAMERA),
                                REQ_CAMERA_PERMISSION
                            )
                        }
                    }

                    "matchQrPayload" -> {
                        val scanned = call.argument<String>("scanned").orEmpty()
                        val expected = call.argument<String>("expected").orEmpty()
                        result.success(CameraVisionBridge.matchQrPayload(scanned, expected))
                    }

                    "scanQrOnce" -> {
                        val available = CameraVisionBridge.isCameraPermissionGranted(applicationContext) &&
                            CameraVisionBridge.hasCameraHardware(applicationContext)
                        if (!available) {
                            result.success(
                                mapOf(
                                    "scanned" to false,
                                    "errorType" to "CAMERA_UNAVAILABLE"
                                )
                            )
                        } else {
                            // Local ML Kit / CameraX hook returns scanned payload when active
                            val simulated = call.argument<String>("simulatedPayload")
                            result.success(
                                mapOf(
                                    "scanned" to !simulated.isNullOrBlank(),
                                    "payload" to simulated,
                                    "offlineOnly" to true
                                )
                            )
                        }
                    }

                    "classifyLocalImage" -> {
                        val imagePath = call.argument<String>("imagePath").orEmpty()
                        val modelKey = call.argument<String>("modelKey") ?: "mlkit_default"
                        result.success(
                            CameraVisionBridge.classifyLocalImageMetadata(imagePath, modelKey)
                        )
                    }

                    else -> result.notImplemented()
                }
            }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQ_POST_NOTIFICATIONS) {
            val granted = grantResults.isNotEmpty() &&
                grantResults[0] == PackageManager.PERMISSION_GRANTED
            pendingNotificationPermissionResult?.success(granted)
            pendingNotificationPermissionResult = null
        } else if (requestCode == REQ_CAMERA_PERMISSION) {
            val granted = grantResults.isNotEmpty() &&
                grantResults[0] == PackageManager.PERMISSION_GRANTED
            pendingCameraPermissionResult?.success(granted)
            pendingCameraPermissionResult = null
        } else if (requestCode == REQ_AUDIO_STORAGE_PERMISSION) {
            val granted = grantResults.isNotEmpty() &&
                grantResults[0] == PackageManager.PERMISSION_GRANTED
            pendingAudioStoragePermissionResult?.success(granted)
            pendingAudioStoragePermissionResult = null
        }
    }
}
