package com.wakequest.wakequest

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.PowerManager
import androidx.core.content.ContextCompat

class AlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            AlarmScheduler.ACTION_ALARM_TRIGGER -> {
                // Hold a short WakeLock to keep CPU awake until AlarmForegroundService starts.
                runCatching {
                    val pm = context.getSystemService(Context.POWER_SERVICE) as PowerManager
                    val wakeLock = pm.newWakeLock(
                        PowerManager.PARTIAL_WAKE_LOCK,
                        "wakequest:AlarmReceiverWakeLock"
                    )
                    wakeLock.acquire(15_000L)
                }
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
