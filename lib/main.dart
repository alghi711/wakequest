import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakequest/core/database/wakequest_database.dart';
import 'package:wakequest/core/models/alarm.dart';
import 'package:wakequest/core/models/app_settings.dart';
import 'package:wakequest/core/repositories/alarm_repository.dart';
import 'package:wakequest/core/repositories/permission_repository.dart';
import 'package:wakequest/core/repositories/quick_alarm_repository.dart';
import 'package:wakequest/core/repositories/sqlite_alarm_repository.dart';
import 'package:wakequest/core/services/alarm_reschedule_service.dart';
import 'package:wakequest/core/services/android_permission_platform_service.dart';
import 'package:wakequest/core/services/exact_alarm_permission_service.dart';
import 'package:wakequest/core/services/native_alarm_scheduler.dart';
import 'package:wakequest/core/services/permission_resume_monitor_service.dart';
import 'package:wakequest/core/services/preferences_service.dart';
import 'package:wakequest/core/services/quick_alarm_recovery_service.dart';
import 'package:wakequest/core/services/quick_alarm_scheduler_service.dart';
import 'package:wakequest/core/services/routine_stats_data_bridge.dart';
import 'package:wakequest/core/services/theme_controller.dart';
import 'package:wakequest/features/alarms/presentation/alarm_form_page.dart';
import 'package:wakequest/features/alarms/presentation/alarm_list_page.dart';
import 'package:wakequest/features/alarms/presentation/quick_alarm_page.dart';
import 'package:wakequest/features/ringing/models/alarm_ring_session.dart';
import 'package:wakequest/features/ringing/presentation/alarm_ring_flow_page.dart';
import 'package:wakequest/features/ringing/presentation/alarm_ring_page.dart';
import 'package:wakequest/features/ringing/presentation/widgets/alarm_completion_summary_sheet.dart';
import 'package:wakequest/features/routine_stats/presentation/morning_routine_session_page.dart';
import 'package:wakequest/features/routine_stats/presentation/routine_stats_page.dart';
import 'package:wakequest/features/settings/presentation/settings_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (kIsWeb) {
    final webPrefs = PreferencesService();
    await webPrefs.load();
    final webTheme = ThemeController(preferencesService: webPrefs);
    runApp(
      WakeQuestApp(
        alarmRepository: MockAlarmRepository(),
        permissionRepository: MockPermissionRepository(),
        preferencesService: webPrefs,
        themeController: webTheme,
      ),
    );
    return;
  }

  final database = WakeQuestDatabase();
  const scheduler = NativeAlarmScheduler();
  final preferencesService = PreferencesService(database: database);
  await preferencesService.load();
  final themeController = ThemeController(
    preferencesService: preferencesService,
  );
  await themeController.initialize();

  final alarmRepository = SqliteAlarmRepository(
    database: database,
    scheduler: scheduler,
  );
  await alarmRepository.initialize();

  final rescheduleService = AlarmRescheduleService(
    repository: alarmRepository,
    scheduler: scheduler,
  );
  await rescheduleService.rescheduleAllActive();

  final permissionRepository = NativePermissionRepository(
    service: const ExactAlarmPermissionService(),
  );
  await permissionRepository.refresh();

  final permissionMonitor = PermissionResumeMonitorService(
    platformService: const AndroidPermissionPlatformService(),
    database: database,
    preferencesService: preferencesService,
    nativePermissionRepository: permissionRepository,
    onExactAlarmNewlyGranted: () async {
      await rescheduleService.rescheduleAllActive();
    },
  )..startObserving();
  unawaited(permissionMonitor.checkNow());

  final quickAlarmService = QuickAlarmSchedulerService(
    repository: QuickAlarmRepository(alarmRepository: alarmRepository),
    scheduler: scheduler,
  );
  final routineStatsBridge = SqliteRoutineStatsBridge(database: database);

  runApp(
    WakeQuestApp(
      alarmRepository: alarmRepository,
      permissionRepository: permissionRepository,
      quickAlarmService: quickAlarmService,
      routineStatsPort: routineStatsBridge,
      preferencesService: preferencesService,
      themeController: themeController,
      permissionMonitor: permissionMonitor,
    ),
  );
}

class WakeQuestApp extends StatefulWidget {
  const WakeQuestApp({
    super.key,
    required this.alarmRepository,
    this.permissionRepository,
    this.quickAlarmService,
    this.routineStatsPort,
    this.preferencesService,
    this.themeController,
    this.permissionMonitor,
  });

  final AlarmRepository alarmRepository;
  final PermissionRepository? permissionRepository;
  final QuickAlarmSchedulerService? quickAlarmService;
  final RoutineStatsRepositoryPort? routineStatsPort;
  final PreferencesService? preferencesService;
  final ThemeController? themeController;
  final PermissionResumeMonitorService? permissionMonitor;

  @override
  State<WakeQuestApp> createState() => _WakeQuestAppState();
}

class _WakeQuestAppState extends State<WakeQuestApp> {
  late final PreferencesService _preferencesService;
  late final ThemeController _themeController;
  late final bool _ownsPreferences;
  late final bool _ownsThemeController;

  @override
  void initState() {
    super.initState();
    _ownsPreferences = widget.preferencesService == null;
    _preferencesService = widget.preferencesService ?? PreferencesService();
    _ownsThemeController = widget.themeController == null;
    _themeController = widget.themeController ??
        ThemeController(preferencesService: _preferencesService);
  }

  @override
  void dispose() {
    if (_ownsThemeController) {
      _themeController.dispose();
    }
    if (_ownsPreferences) {
      _preferencesService.dispose();
    }
    super.dispose();
  }

  void _handleSettingsChanged(AppSettings next) {
    unawaited(_preferencesService.save(next));
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([_preferencesService, _themeController]),
      builder: (context, _) {
        return MaterialApp(
          title: 'WakeQuest — Smart Alarm',
          debugShowCheckedModeBanner: false,
          theme: _themeController.lightTheme,
          darkTheme: _themeController.darkTheme,
          themeMode: _themeController.themeMode,
          home: _WakeQuestHome(
            alarmRepository: widget.alarmRepository,
            permissionRepository: widget.permissionRepository,
            quickAlarmService: widget.quickAlarmService,
            routineStatsPort: widget.routineStatsPort,
            permissionMonitor: widget.permissionMonitor,
            settings: _preferencesService.current,
            onSettingsChanged: _handleSettingsChanged,
          ),
        );
      },
    );
  }
}

class _WakeQuestHome extends StatefulWidget {
  const _WakeQuestHome({
    required this.alarmRepository,
    this.permissionRepository,
    this.quickAlarmService,
    this.routineStatsPort,
    this.permissionMonitor,
    required this.settings,
    required this.onSettingsChanged,
  });

  final AlarmRepository alarmRepository;
  final PermissionRepository? permissionRepository;
  final QuickAlarmSchedulerService? quickAlarmService;
  final RoutineStatsRepositoryPort? routineStatsPort;
  final PermissionResumeMonitorService? permissionMonitor;
  final AppSettings settings;
  final ValueChanged<AppSettings> onSettingsChanged;

  @override
  State<_WakeQuestHome> createState() => _WakeQuestHomeState();
}

class _WakeQuestHomeState extends State<_WakeQuestHome>
    with WidgetsBindingObserver {
  int? _activeRingAlarmId;
  bool _checkingPendingLaunch = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (!kIsWeb) {
      NativeAlarmScheduler.defaultChannel.setMethodCallHandler(
        _handleNativeAlarmChannelCall,
      );
      WidgetsBinding.instance.addPostFrameCallback((_) {
        unawaited(_checkPendingNativeAlarmLaunch());
      });
    }
  }

  @override
  void dispose() {
    if (!kIsWeb) {
      NativeAlarmScheduler.defaultChannel.setMethodCallHandler(null);
    }
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<dynamic> _handleNativeAlarmChannelCall(MethodCall call) async {
    if (call.method == 'onAlarmTriggered' && call.arguments is Map) {
      final args = Map<String, dynamic>.from(call.arguments as Map);
      final alarmId = (args['alarmId'] as num?)?.toInt();
      if (alarmId != null && alarmId > 0) {
        final fullScreen = args['fullScreenGranted'] as bool? ?? true;
        final label = args['label'] as String?;
        await _launchRingFlowForNativeAlarm(
          alarmId: alarmId,
          fallbackLabel: label,
          fullScreenGranted: fullScreen,
        );
      }
      return true;
    }
    return null;
  }

  Future<void> _checkPendingNativeAlarmLaunch() async {
    if (kIsWeb || !mounted || _checkingPendingLaunch || _activeRingAlarmId != null) {
      return;
    }
    _checkingPendingLaunch = true;
    try {
      Map<String, dynamic>? launch;
      try {
        launch = await NativeAlarmScheduler.defaultChannel
            .invokeMapMethod<String, dynamic>('getPendingAlarmLaunch');
      } on MissingPluginException {
        return;
      } on PlatformException {
        return;
      }

      if (launch != null) {
        final alarmId = (launch['alarmId'] as num?)?.toInt();
        if (alarmId != null && alarmId > 0) {
          await _launchRingFlowForNativeAlarm(
            alarmId: alarmId,
            fallbackLabel: launch['label'] as String?,
            fullScreenGranted: launch['fullScreenGranted'] as bool? ?? true,
          );
          return;
        }
      }

      // Also check if AlarmForegroundService is currently actively ringing
      Map<String, dynamic>? fg;
      try {
        fg = await NativeAlarmScheduler.defaultChannel
            .invokeMapMethod<String, dynamic>('getAlarmForegroundStatus');
      } on MissingPluginException {
        return;
      } on PlatformException {
        return;
      }

      if (fg != null && fg['isRunning'] == true) {
        final activeId = (fg['activeAlarmId'] as num?)?.toInt();
        if (activeId != null && activeId > 0) {
          await _launchRingFlowForNativeAlarm(
            alarmId: activeId,
            fallbackLabel: fg['activeLabel'] as String?,
            fullScreenGranted: widget.permissionRepository
                    ?.isGranted(AppPermissionType.fullScreenIntent) ??
                true,
          );
        }
      }
    } finally {
      _checkingPendingLaunch = false;
    }
  }

  Future<void> _launchRingFlowForNativeAlarm({
    required int alarmId,
    String? fallbackLabel,
    required bool fullScreenGranted,
  }) async {
    if (!mounted || _activeRingAlarmId == alarmId) return;
    _activeRingAlarmId = alarmId;

    Alarm? alarm;
    final repo = widget.alarmRepository;
    if (repo is SqliteAlarmRepository) {
      alarm = await repo.fetchAlarmById(alarmId);
    }
    alarm ??= repo.getById(alarmId);
    alarm ??= AlarmRingSession.mockSample().alarm.copyWith(
          id: alarmId,
          label: (fallbackLabel != null && fallbackLabel.trim().isNotEmpty)
              ? fallbackLabel.trim()
              : 'WakeQuest Alarm',
        );

    if (!mounted) {
      _activeRingAlarmId = null;
      return;
    }

    final session = AlarmRingSession.fromAlarm(alarm);
    try {
      await _pushRingFlowPage(
        context,
        session: session,
        fullScreenGranted: fullScreenGranted,
        isLiveNativeAlarm: true,
      );
    } finally {
      _activeRingAlarmId = null;
    }
  }

  Future<void> _stopNativeAlarmAudioAndFlags(
    int alarmId, {
    required bool emergency,
  }) async {
    if (kIsWeb) return;
    const scheduler = NativeAlarmScheduler();
    await scheduler.stopActiveAlarm(alarmId, emergency: emergency);
    try {
      await NativeAlarmScheduler.defaultChannel
          .invokeMethod<bool>('releaseAlarmWindowFlags');
    } on MissingPluginException {
      // Safe no-op in non-Android test environments.
    } on PlatformException {
      // Ignore release errors safely.
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      final repo = widget.permissionRepository;
      if (repo is NativePermissionRepository) {
        repo.refresh();
      }
      final alarmRepo = widget.alarmRepository;
      if (alarmRepo is SqliteAlarmRepository) {
        final recovery = QuickAlarmRecoveryService(
          alarmRepository: alarmRepo,
          quickAlarmRepository: QuickAlarmRepository(alarmRepository: alarmRepo),
          scheduler: alarmRepo.scheduler,
        );
        unawaited(recovery.recoverAfterRestart());
      }
      unawaited(_checkPendingNativeAlarmLaunch());
    }
  }

  Future<void> _openAlarmForm(BuildContext context, {Alarm? existing}) async {
    final result = await Navigator.of(context).push<AlarmFormResult>(
      MaterialPageRoute(
        builder: (_) => AlarmFormPage(
          initialAlarm: existing,
          existingAlarms: widget.alarmRepository.alarms,
        ),
      ),
    );

    if (result == null || !context.mounted) return;

    if (result.action == AlarmFormAction.deleted) {
      final deleted = result.alarm;
      widget.alarmRepository.deleteAlarm(deleted.id);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              'Alarm "${deleted.displayLabel}" (${deleted.formattedTime}) dihapus',
            ),
            behavior: SnackBarBehavior.floating,
            action: SnackBarAction(
              label: 'Urungkan',
              onPressed: () => widget.alarmRepository.restoreAlarm(deleted),
            ),
          ),
        );
      return;
    }

    final savedAlarm = result.alarm;
    if (existing == null) {
      final created = widget.alarmRepository.addAlarm(savedAlarm);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Alarm "${created.displayLabel}" (${created.formattedTime}) dibuat',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } else {
      widget.alarmRepository.updateAlarm(savedAlarm);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Alarm "${savedAlarm.displayLabel}" (${savedAlarm.formattedTime}) diperbarui',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _openQuickAlarm(BuildContext context) async {
    await Navigator.of(context).push<Alarm>(
      MaterialPageRoute(
        builder: (_) => QuickAlarmPage(
          repository: widget.alarmRepository,
          quickAlarmService: widget.quickAlarmService,
        ),
      ),
    );
  }

  Future<void> _openRingPreview(BuildContext context) async {
    final nextAlarm = widget.alarmRepository.nextActiveAlarm();
    final session = nextAlarm != null
        ? AlarmRingSession.fromAlarm(nextAlarm)
        : AlarmRingSession.mockSample();
    final fullScreenGranted = widget.permissionRepository
            ?.isGranted(AppPermissionType.fullScreenIntent) ??
        true;

    await _pushRingFlowPage(
      context,
      session: session,
      fullScreenGranted: fullScreenGranted,
      isLiveNativeAlarm: false,
    );
  }

  Future<void> _pushRingFlowPage(
    BuildContext context, {
    required AlarmRingSession session,
    required bool fullScreenGranted,
    required bool isLiveNativeAlarm,
  }) async {
    await Navigator.of(context).push<AlarmCompletionSummary>(
      MaterialPageRoute(
        builder: (ringCtx) => AlarmRingFlowPage(
          initialSession: session,
          fullScreenIntentGranted: fullScreenGranted,
          onRequestFullScreenPermission: () => widget.permissionRepository
              ?.setPermission(AppPermissionType.fullScreenIntent, true),
          onEmergencyStopTriggered: (_) {
            if (isLiveNativeAlarm) {
              unawaited(
                _stopNativeAlarmAudioAndFlags(
                  session.alarm.id,
                  emergency: true,
                ),
              );
            }
          },
          onFlowCompleted: (summary) {
            if (isLiveNativeAlarm) {
              final isEmergency =
                  summary.action == AlarmRingAction.emergencyStopped;
              unawaited(
                _stopNativeAlarmAudioAndFlags(
                  session.alarm.id,
                  emergency: isEmergency,
                ),
              );
              if (summary.action == AlarmRingAction.snoozed) {
                final snoozeMin = session.alarm.snoozeDurationMin > 0
                    ? session.alarm.snoozeDurationMin
                    : widget.settings.defaultSnoozeMinutes;
                final snoozeTarget =
                    DateTime.now().add(Duration(minutes: snoozeMin));
                unawaited(
                  const NativeAlarmScheduler().scheduleAt(
                    session.alarm.copyWith(enabled: true),
                    snoozeTarget,
                  ),
                );
              } else if (!session.alarm.repeatEnabled) {
                widget.alarmRepository.toggleAlarm(session.alarm.id, false);
              } else {
                unawaited(
                  const NativeAlarmScheduler().scheduleAlarm(session.alarm),
                );
              }
            }
            final port = widget.routineStatsPort;
            if (port != null) {
              unawaited(
                port.recordAlarmCompletion(summary, alarmId: session.alarm.id),
              );
            }
          },
          onStartMorningRoutine: () {
            Navigator.of(ringCtx).pushReplacement(
              MaterialPageRoute(
                builder: (_) => MorningRoutineSessionPage(
                  alarmLabel: session.alarm.displayLabel,
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _openRoutineStats(BuildContext context) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => RoutineStatsPage(
          repositoryPort: widget.routineStatsPort,
        ),
      ),
    );
  }

  Future<void> _openSettings(BuildContext context) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (settingsCtx) => SettingsPage(
          initialSettings: widget.settings,
          permissionRepository: widget.permissionRepository,
          onSettingsChanged: widget.onSettingsChanged,
          onRecheckPermissions: () {
            final monitor = widget.permissionMonitor;
            if (monitor != null) {
              unawaited(monitor.checkNow());
              return;
            }
            final repo = widget.permissionRepository;
            if (repo is NativePermissionRepository) {
              unawaited(repo.refresh());
            }
          },
          onTestAlarmSimulation: () {
            Navigator.of(settingsCtx).pop();
            unawaited(_openRingPreview(context));
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlarmListPage(
      repository: widget.alarmRepository,
      permissionRepository: widget.permissionRepository,
      onCreateAlarm: () => _openAlarmForm(context),
      onCreateQuickAlarm: () => _openQuickAlarm(context),
      onEditAlarm: (alarm) => _openAlarmForm(context, existing: alarm),
      onPreviewRing: () => _openRingPreview(context),
      onOpenRoutineStats: () => _openRoutineStats(context),
      onOpenSettings: () => _openSettings(context),
    );
  }
}
