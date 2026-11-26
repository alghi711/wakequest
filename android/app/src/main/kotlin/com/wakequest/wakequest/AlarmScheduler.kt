package com.wakequest.wakequest

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import org.json.JSONObject

data class NativeScheduleResult(
    val scheduled: Boolean,
    val exact: Boolean,
    val triggerAtMillis: Long,
    val fallbackReason: String? = null
)

data class AlarmPayload(
    val alarmId: Int,
    val triggerAtMillis: Long,
    val label: String,
    val soundSource: String = "BUNDLED",
    val soundUri: String = "sunrise_chime",
    val vibrationPattern: String = "STANDARD",
    val gentleWakeEnabled: Boolean = true,
    val volumeStart: Int = 20,
    val volumeMax: Int = 80,
    val quickAlarm: Boolean = false,
    val repeatEnabled: Boolean = false,
    val hour: Int = 0,
    val minute: Int = 0,
    val daysOfWeek: List<Int> = emptyList()
)

object AlarmScheduler {
    const val ACTION_ALARM_TRIGGER = "com.wakequest.wakequest.ALARM_TRIGGER"
    const val ACTION_EMERGENCY_STOP = "com.wakequest.wakequest.EMERGENCY_STOP"
    const val ACTION_STOP_ALARM = "com.wakequest.wakequest.STOP_ALARM"

    const val EXTRA_ALARM_ID = "alarm_id"
    const val EXTRA_ALARM_LABEL = "alarm_label"
    const val EXTRA_SOUND_SOURCE = "sound_source"
    const val EXTRA_SOUND_URI = "sound_uri"
    const val EXTRA_VIBRATION_PATTERN = "vibration_pattern"
    const val EXTRA_GENTLE_WAKE = "gentle_wake_enabled"
    const val EXTRA_VOLUME_START = "volume_start"
    const val EXTRA_VOLUME_MAX = "volume_max"
    const val EXTRA_EMERGENCY = "emergency_stop"

    private const val PREFS_NAME = "wakequest_alarm_schedules"
    private const val SNOOZE_REQUEST_OFFSET = 1_000_000
    private const val WAKEUP_CHECK_REQUEST_OFFSET = 2_000_000

    fun canScheduleExactAlarms(context: Context): Boolean {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            alarmManager.canScheduleExactAlarms()
        } else {
            true
        }
    }

    fun scheduleAlarm(
        context: Context,
        payload: AlarmPayload
    ): NativeScheduleResult {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val pendingIntent = buildPendingIntent(
            context = context,
            requestCode = payload.alarmId,
            payload = payload,
            createIfMissing = true
        ) ?: return NativeScheduleResult(
            scheduled = false,
            exact = false,
            triggerAtMillis = payload.triggerAtMillis,
            fallbackReason = "PENDING_INTENT_UNAVAILABLE"
        )

        persistScheduleRecord(context, payload)

        val exactAllowed = canScheduleExactAlarms(context)
        return if (exactAllowed) {
            alarmManager.setExactAndAllowWhileIdle(
                AlarmManager.RTC_WAKEUP,
                payload.triggerAtMillis,
                pendingIntent
            )
            NativeScheduleResult(
                scheduled = true,
                exact = true,
                triggerAtMillis = payload.triggerAtMillis,
                fallbackReason = null
            )
        } else {
            alarmManager.setAndAllowWhileIdle(
                AlarmManager.RTC_WAKEUP,
                payload.triggerAtMillis,
                pendingIntent
            )
            NativeScheduleResult(
                scheduled = true,
                exact = false,
                triggerAtMillis = payload.triggerAtMillis,
                fallbackReason = "EXACT_ALARM_PERMISSION_DENIED"
            )
        }
    }

    /**
     * Cancels primary, snooze, and wake-up check AlarmManager schedules for [alarmId].
     */
    fun cancelAlarm(context: Context, alarmId: Int): Boolean {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        var cancelledAny = false

        val requestCodes = listOf(
            alarmId,
            alarmId + SNOOZE_REQUEST_OFFSET,
            alarmId + WAKEUP_CHECK_REQUEST_OFFSET
        )

        for (requestCode in requestCodes) {
            val existing = buildPendingIntent(
                context = context,
                requestCode = requestCode,
                payload = AlarmPayload(alarmId = alarmId, triggerAtMillis = 0L, label = ""),
                createIfMissing = false
            )
            if (existing != null) {
                alarmManager.cancel(existing)
                existing.cancel()
                cancelledAny = true
            }
        }
        removeScheduleRecord(context, alarmId)
        return cancelledAny
    }

    fun readAllPersistedSchedules(context: Context): List<AlarmPayload> {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val result = mutableListOf<AlarmPayload>()
        for ((_, raw) in prefs.all) {
            val jsonStr = raw as? String ?: continue
            try {
                val obj = JSONObject(jsonStr)
                val daysArr = obj.optJSONArray("daysOfWeek")
                val days = mutableListOf<Int>()
                if (daysArr != null) {
                    for (i in 0 until daysArr.length()) {
                        days.add(daysArr.optInt(i))
                    }
                }
                result.add(
                    AlarmPayload(
                        alarmId = obj.getInt("alarmId"),
                        triggerAtMillis = obj.getLong("triggerAtMillis"),
                        label = obj.optString("label", "Alarm"),
                        soundSource = obj.optString("soundSource", "BUNDLED"),
                        soundUri = obj.optString("soundUri", "sunrise_chime"),
                        vibrationPattern = obj.optString("vibrationPattern", "STANDARD"),
                        gentleWakeEnabled = obj.optBoolean("gentleWakeEnabled", true),
                        volumeStart = obj.optInt("volumeStart", 20),
                        volumeMax = obj.optInt("volumeMax", 80),
                        quickAlarm = obj.optBoolean("quickAlarm", false),
                        repeatEnabled = obj.optBoolean("repeatEnabled", false),
                        hour = obj.optInt("hour", 0),
                        minute = obj.optInt("minute", 0),
                        daysOfWeek = days
                    )
                )
            } catch (_: Exception) {
                // Skip corrupt schedule record safely.
            }
        }
        return result
    }

    private fun persistScheduleRecord(context: Context, payload: AlarmPayload) {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val obj = JSONObject().apply {
            put("alarmId", payload.alarmId)
            put("triggerAtMillis", payload.triggerAtMillis)
            put("label", payload.label)
            put("soundSource", payload.soundSource)
            put("soundUri", payload.soundUri)
            put("vibrationPattern", payload.vibrationPattern)
            put("gentleWakeEnabled", payload.gentleWakeEnabled)
            put("volumeStart", payload.volumeStart)
            put("volumeMax", payload.volumeMax)
            put("quickAlarm", payload.quickAlarm)
            put("repeatEnabled", payload.repeatEnabled)
            put("hour", payload.hour)
            put("minute", payload.minute)
            put("daysOfWeek", org.json.JSONArray(payload.daysOfWeek))
        }
        prefs.edit().putString("alarm_${payload.alarmId}", obj.toString()).apply()
    }

    private fun removeScheduleRecord(context: Context, alarmId: Int) {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        prefs.edit().remove("alarm_$alarmId").apply()
    }

    private fun buildPendingIntent(
        context: Context,
        requestCode: Int,
        payload: AlarmPayload,
        createIfMissing: Boolean
    ): PendingIntent? {
        val intent = Intent(context, AlarmReceiver::class.java).apply {
            action = ACTION_ALARM_TRIGGER
            putExtra(EXTRA_ALARM_ID, payload.alarmId)
            putExtra(EXTRA_ALARM_LABEL, payload.label)
            putExtra(EXTRA_SOUND_SOURCE, payload.soundSource)
            putExtra(EXTRA_SOUND_URI, payload.soundUri)
            putExtra(EXTRA_VIBRATION_PATTERN, payload.vibrationPattern)
            putExtra(EXTRA_GENTLE_WAKE, payload.gentleWakeEnabled)
            putExtra(EXTRA_VOLUME_START, payload.volumeStart)
            putExtra(EXTRA_VOLUME_MAX, payload.volumeMax)
        }
        val baseFlag = if (createIfMissing) {
            PendingIntent.FLAG_UPDATE_CURRENT
        } else {
            PendingIntent.FLAG_NO_CREATE
        }
        val flags = baseFlag or PendingIntent.FLAG_IMMUTABLE
        return PendingIntent.getBroadcast(context, requestCode, intent, flags)
    }
}
