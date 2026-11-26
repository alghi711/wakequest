import 'package:wakequest/core/models/alarm.dart';
import 'package:wakequest/core/repositories/permission_repository.dart';
import 'package:wakequest/core/services/exact_alarm_permission_service.dart';
import 'package:wakequest/core/services/full_screen_notification_service.dart';

/// Effective delivery strategy when an alarm fires on Android (especially Android 14+).
enum FullScreenDeliveryMode {
  /// Full-screen intent permission and notifications are granted: alarm opens directly over lock screen.
  fullScreenActivity,

  /// Notifications are granted, but Android 14+ Full-Screen Intent is denied:
  /// degrades cleanly to a high-priority heads-up notification with Buka Alarm & Hentikan Darurat actions.
  highPriorityHeadsUpFallback,

  /// Even post-notifications permission is denied: system notification cannot display,
  /// so in-app banner & prompt must direct user to re-enable notifications immediately.
  inAppOnlyBlockedNotifications,
}

/// Deterministic decision model for full-screen alarm delivery and fallback UX.
class FullScreenDeliveryPlan {
  const FullScreenDeliveryPlan({
    required this.mode,
    required this.notificationsGranted,
    required this.fullScreenIntentGranted,
    required this.shouldShowFallbackBanner,
    required this.canLaunchFullScreen,
    required this.emergencyStopViaNotificationAvailable,
    required this.advisoryMessage,
    this.recommendedSettingsAction,
  });

  final FullScreenDeliveryMode mode;
  final bool notificationsGranted;
  final bool fullScreenIntentGranted;
  final bool shouldShowFallbackBanner;
  final bool canLaunchFullScreen;
  final bool emergencyStopViaNotificationAvailable;
  final String advisoryMessage;
  final AppPermissionType? recommendedSettingsAction;
}

/// Outcome returned after dispatching an alarm through [FullScreenFallbackService].
class FullScreenDispatchOutcome {
  const FullScreenDispatchOutcome({
    required this.plan,
    required this.notificationResult,
    required this.dispatchedViaFallback,
  });

  final FullScreenDeliveryPlan plan;
  final FullScreenNotificationResult notificationResult;
  final bool dispatchedViaFallback;
}

/// Coordinates Android 14+ Full-Screen Intent permission checks and guarantees
/// a graceful fallback to high-priority notification with Emergency Stop when
/// `USE_FULL_SCREEN_INTENT` is revoked.
class FullScreenFallbackService {
  const FullScreenFallbackService({
    ExactAlarmPermissionService? permissionService,
    FullScreenNotificationService? notificationService,
  })  : _permissionService =
            permissionService ?? const ExactAlarmPermissionService(),
        _notificationService =
            notificationService ?? const FullScreenNotificationService();

  final ExactAlarmPermissionService _permissionService;
  final FullScreenNotificationService _notificationService;

  Future<FullScreenDeliveryPlan> evaluateDeliveryPlan() async {
    final permissions = await _permissionService.checkPermissions();
    final channelCanFullScreen =
        await _notificationService.canUseFullScreenIntent();

    final notificationsGranted = permissions.notifications;
    final fullScreenGranted =
        permissions.fullScreenIntent && channelCanFullScreen;

    if (!notificationsGranted) {
      return const FullScreenDeliveryPlan(
        mode: FullScreenDeliveryMode.inAppOnlyBlockedNotifications,
        notificationsGranted: false,
        fullScreenIntentGranted: false,
        shouldShowFallbackBanner: true,
        canLaunchFullScreen: false,
        emergencyStopViaNotificationAvailable: false,
        advisoryMessage:
            'Izin Notifikasi nonaktif. Aktifkan notifikasi agar alarm dan tombol Hentikan Darurat dapat tampil saat layar terkunci.',
        recommendedSettingsAction: AppPermissionType.notifications,
      );
    }

    if (!fullScreenGranted) {
      return const FullScreenDeliveryPlan(
        mode: FullScreenDeliveryMode.highPriorityHeadsUpFallback,
        notificationsGranted: true,
        fullScreenIntentGranted: false,
        shouldShowFallbackBanner: true,
        canLaunchFullScreen: false,
        emergencyStopViaNotificationAvailable: true,
        advisoryMessage:
            'Izin Layar Penuh belum aktif. WakeQuest menggunakan notifikasi prioritas tinggi dengan tombol Buka Alarm & Hentikan Darurat.',
        recommendedSettingsAction: AppPermissionType.fullScreenIntent,
      );
    }

    return const FullScreenDeliveryPlan(
      mode: FullScreenDeliveryMode.fullScreenActivity,
      notificationsGranted: true,
      fullScreenIntentGranted: true,
      shouldShowFallbackBanner: false,
      canLaunchFullScreen: true,
      emergencyStopViaNotificationAvailable: true,
      advisoryMessage:
          'Izin Layar Penuh aktif — alarm dapat membuka layar penuh otomatis di atas layar terkunci.',
    );
  }

  Future<FullScreenDispatchOutcome> dispatchWithFallback(Alarm alarm) async {
    final plan = await evaluateDeliveryPlan();

    if (plan.mode == FullScreenDeliveryMode.inAppOnlyBlockedNotifications) {
      return FullScreenDispatchOutcome(
        plan: plan,
        notificationResult: FullScreenNotificationResult(
          shown: false,
          usedFullScreenIntent: false,
          emergencyActionAttached: false,
          fallbackAdvisory: plan.advisoryMessage,
        ),
        dispatchedViaFallback: true,
      );
    }

    final result = await _notificationService.showAlarmNotification(alarm);
    return FullScreenDispatchOutcome(
      plan: plan,
      notificationResult: result,
      dispatchedViaFallback: !result.usedFullScreenIntent,
    );
  }

  Future<bool> openFullScreenPermissionSettings() {
    return _permissionService
        .openPermissionSettings(AppPermissionType.fullScreenIntent);
  }

  Future<bool> openRecommendedPermissionSettings(FullScreenDeliveryPlan plan) {
    final action = plan.recommendedSettingsAction;
    if (action == null) return Future<bool>.value(false);
    return _permissionService.openPermissionSettings(action);
  }
}
