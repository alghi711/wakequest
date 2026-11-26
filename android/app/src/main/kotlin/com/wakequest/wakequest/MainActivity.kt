package com.wakequest.wakequest

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val ALARM_CHANNEL = "com.wakequest.wakequest/alarm_scheduler"
        private const val PERMISSION_CHANNEL = "com.wakequest.wakequest/permissions"
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, ALARM_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "scheduleAlarm" -> {
                        val alarmId = call.argument<Int>("alarmId")
                        val triggerAtMillis = call.argument<Number>("triggerAtMillis")?.toLong()
                        val label = call.argument<String>("label").orEmpty()
                        if (alarmId == null || triggerAtMillis == null) {
                            result.error("INVALID_ARGS", "alarmId and triggerAtMillis are required", null)
                            return@setMethodCallHandler
                        }
                        val scheduled = AlarmScheduler.scheduleAlarm(
                            context = applicationContext,
                            alarmId = alarmId,
                            triggerAtMillis = triggerAtMillis,
                            label = label
                        )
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

                    "canScheduleExactAlarms" -> {
                        result.success(AlarmScheduler.canScheduleExactAlarms(applicationContext))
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

                    "openPermissionSettings" -> {
                        val type = call.argument<String>("type").orEmpty()
                        result.success(PermissionChecker.openPermissionSettings(applicationContext, type))
                    }

                    else -> result.notImplemented()
                }
            }
    }
}
