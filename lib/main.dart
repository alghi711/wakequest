import 'dart:async';

import 'package:flutter/foundation.dart';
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
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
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

    await Navigator.of(context).push<AlarmCompletionSummary>(
      MaterialPageRoute(
        builder: (ringCtx) => AlarmRingFlowPage(
          initialSession: session,
          fullScreenIntentGranted: fullScreenGranted,
          onRequestFullScreenPermission: () => widget.permissionRepository
              ?.setPermission(AppPermissionType.fullScreenIntent, true),
          onFlowCompleted: (summary) {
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
