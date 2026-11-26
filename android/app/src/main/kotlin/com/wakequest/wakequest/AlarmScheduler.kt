package com.wakequest.wakequest

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build

data class NativeScheduleResult(
    val scheduled: Boolean,
    val exact: Boolean,
    val triggerAtMillis: Long,
    val fallbackReason: String? = null
)

object AlarmScheduler {
    const val ACTION_ALARM_TRIGGER = "com.wakequest.wakequest.ALARM_TRIGGER"
    const val EXTRA_ALARM_ID = "alarm_id"
    const val EXTRA_ALARM_LABEL = "alarm_label"
    const val EXTRA_IS_SNOOZE = "is_snooze"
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
        alarmId: Int,
        triggerAtMillis: Long,
        label: String
    ): NativeScheduleResult {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val pendingIntent = buildPendingIntent(
            context = context,
            requestCode = alarmId,
            alarmId = alarmId,
            label = label,
            createIfMissing = true
        ) ?: return NativeScheduleResult(
            scheduled = false,
            exact = false,
            triggerAtMillis = triggerAtMillis,
            fallbackReason = "PENDING_INTENT_UNAVAILABLE"
        )

        val exactAllowed = canScheduleExactAlarms(context)
        return if (exactAllowed) {
            alarmManager.setExactAndAllowWhileIdle(
                AlarmManager.RTC_WAKEUP,
                triggerAtMillis,
                pendingIntent
            )
            NativeScheduleResult(
                scheduled = true,
                exact = true,
                triggerAtMillis = triggerAtMillis,
                fallbackReason = null
            )
        } else {
            alarmManager.setAndAllowWhileIdle(
                AlarmManager.RTC_WAKEUP,
                triggerAtMillis,
                pendingIntent
            )
            NativeScheduleResult(
                scheduled = true,
                exact = false,
                triggerAtMillis = triggerAtMillis,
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
                alarmId = alarmId,
                label = "",
                createIfMissing = false
            )
            if (existing != null) {
                alarmManager.cancel(existing)
                existing.cancel()
                cancelledAny = true
            }
        }
        return cancelledAny
    }

    private fun buildPendingIntent(
        context: Context,
        requestCode: Int,
        alarmId: Int,
        label: String,
        createIfMissing: Boolean
    ): PendingIntent? {
        val intent = Intent(context, AlarmReceiver::class.java).apply {
            action = ACTION_ALARM_TRIGGER
            putExtra(EXTRA_ALARM_ID, alarmId)
            putExtra(EXTRA_ALARM_LABEL, label)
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
