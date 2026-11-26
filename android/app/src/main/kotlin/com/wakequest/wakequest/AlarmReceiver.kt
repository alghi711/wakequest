package com.wakequest.wakequest

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import androidx.core.content.ContextCompat

class AlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            AlarmScheduler.ACTION_ALARM_TRIGGER -> {
                val serviceIntent = Intent(context, AlarmForegroundService::class.java).apply {
                    action = AlarmScheduler.ACTION_ALARM_TRIGGER
                    putExtras(intent)
                }
                ContextCompat.startForegroundService(context, serviceIntent)
            }

            AlarmScheduler.ACTION_EMERGENCY_STOP,
            AlarmScheduler.ACTION_STOP_ALARM -> {
                val alarmId = intent.getIntExtra(AlarmScheduler.EXTRA_ALARM_ID, -1)
                if (intent.action == AlarmScheduler.ACTION_EMERGENCY_STOP && alarmId > 0) {
                    AlarmForegroundService.recordEmergencyStopEvent(
                        context.applicationContext,
                        alarmId
                    )
                }
                val stopIntent = Intent(context, AlarmForegroundService::class.java).apply {
                    action = intent.action
                    putExtras(intent)
                }
                context.stopService(stopIntent)
            }
        }
    }
}
