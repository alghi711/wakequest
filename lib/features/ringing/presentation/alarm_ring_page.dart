import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/app/widgets/brutal_widgets.dart';
import 'package:wakequest/core/models/alarm_challenge.dart';
import 'package:wakequest/features/ringing/models/alarm_ring_session.dart';
import 'package:wakequest/features/ringing/presentation/widgets/emergency_stop_control.dart';
import 'package:wakequest/features/ringing/presentation/widgets/fullscreen_permission_fallback_card.dart';
import 'package:wakequest/features/ringing/presentation/widgets/gentle_wake_panel.dart';
import 'package:wakequest/features/ringing/presentation/widgets/smart_snooze_control.dart';
import 'package:wakequest/features/ringing/presentation/widgets/wakeup_check_dialog.dart';

enum AlarmRingAction {
  startChallenge,
  dismissDirect,
  snoozed,
  emergencyStopped,
}

class AlarmRingResult {
  const AlarmRingResult({
    required this.action,
    required this.session,
  });

  final AlarmRingAction action;
  final AlarmRingSession session;
}

/// Full-screen WakeQuest alarm ringing page designed with Neo-Brutalist Pop
/// high-contrast visual hierarchy for half-asleep readability.
class AlarmRingPage extends StatefulWidget {
  const AlarmRingPage({
    super.key,
    this.session,
    this.initialNow,
    this.fullScreenIntentGranted = true,
    this.onStartChallenge,
    this.onDismissDirect,
    this.onSnooze,
    this.onEmergencyStop,
    this.onWakeUpCheckResult,
    this.onRequestFullScreenPermission,
  });

  /// Active ringing session; defaults to [AlarmRingSession.mockSample] when omitted.
  final AlarmRingSession? session;

  /// Optional deterministic clock for widget tests.
  final DateTime? initialNow;

  /// Whether Android 14+ full-screen intent permission is granted.
  /// When `false`, displays the fallback high-priority notification banner.
  final bool fullScreenIntentGranted;

  final ValueChanged<AlarmRingSession>? onStartChallenge;
  final ValueChanged<AlarmRingSession>? onDismissDirect;
  final ValueChanged<AlarmRingSession>? onSnooze;
  final ValueChanged<AlarmRingSession>? onEmergencyStop;
  final ValueChanged<WakeUpCheckOutcome>? onWakeUpCheckResult;
  final VoidCallback? onRequestFullScreenPermission;

  @override
  State<AlarmRingPage> createState() => _AlarmRingPageState();
}

class _AlarmRingPageState extends State<AlarmRingPage> {
  late AlarmRingSession _session;
  late DateTime _now;
  Timer? _clockTimer;
  Timer? _gentleWakeTimer;
  bool _isRampPaused = false;
  late bool _fullScreenGranted;
  bool _fallbackDismissed = false;

  @override
  void initState() {
    super.initState();
    _now = widget.initialNow ?? DateTime.now();
    _session = widget.session ?? AlarmRingSession.mockSample(now: _now);
    _fullScreenGranted = widget.fullScreenIntentGranted;
    if (widget.initialNow == null) {
      _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) {
          setState(() => _now = DateTime.now());
        }
      });
      if (_session.alarm.gentleWakeEnabled) {
        _gentleWakeTimer = Timer.periodic(const Duration(seconds: 2), (_) {
          if (!mounted || _isRampPaused || !_session.isSoundPlaying) return;
          if (_session.currentVolumePercent < _session.alarm.volumeMax) {
            _stepGentleWakeVolume(5);
          }
        });
      }
    }
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    _gentleWakeTimer?.cancel();
    super.dispose();
  }

  void _stepGentleWakeVolume([int delta = 10]) {
    final maxSafe = _session.alarm.volumeMax;
    final nextVol = (_session.currentVolumePercent + delta).clamp(0, maxSafe);
    if (nextVol != _session.currentVolumePercent) {
      setState(() {
        _session = _session.copyWith(currentVolumePercent: nextVol);
      });
    }
  }

  void _toggleRampPause() {
    setState(() => _isRampPaused = !_isRampPaused);
  }

  void _handleRequestFullScreenPermission() {
    if (widget.onRequestFullScreenPermission != null) {
      widget.onRequestFullScreenPermission!();
    } else {
      setState(() => _fullScreenGranted = true);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Izin layar penuh diaktifkan (simulasi).'),
            behavior: SnackBarBehavior.floating,
          ),
        );
    }
  }

  Future<void> _openWakeUpCheckPreview() async {
    final outcome = await WakeUpCheckDialog.show(
      context,
      alarmLabel: _session.alarm.displayLabel,
      delayMinutes: _session.alarm.wakeupCheckDelayMin,
      autoTick: widget.initialNow == null,
    );
    if (outcome == null || !mounted) return;
    widget.onWakeUpCheckResult?.call(outcome);
    final msg = outcome == WakeUpCheckOutcome.confirmedAwake
        ? 'Konfirmasi bangun berhasil — alarm tidak akan berbunyi ulang.'
        : 'Tidak merespons Wake-up Check — alarm berbunyi kembali!';
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(msg),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  void _handlePrimaryAction() {
    if (_session.hasChallenges) {
      if (widget.onStartChallenge != null) {
        widget.onStartChallenge!(_session);
      } else if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop(
          AlarmRingResult(
            action: AlarmRingAction.startChallenge,
            session: _session,
          ),
        );
      }
    } else {
      if (widget.onDismissDirect != null) {
        widget.onDismissDirect!(_session);
      } else if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop(
          AlarmRingResult(
            action: AlarmRingAction.dismissDirect,
            session: _session,
          ),
        );
      }
    }
  }

  void _handleSnooze() {
    if (!_session.canSnooze) return;
    final updated = _session.copyWith(snoozeUsed: _session.snoozeUsed + 1);
    setState(() => _session = updated);
    if (widget.onSnooze != null) {
      widget.onSnooze!(updated);
    } else if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop(
        AlarmRingResult(
          action: AlarmRingAction.snoozed,
          session: updated,
        ),
      );
    }
  }

  void _handleEmergencyStop() {
    final stoppedSession = _session.copyWith(
      isSoundPlaying: false,
      isVibrating: false,
    );
    setState(() => _session = stoppedSession);
    if (widget.onEmergencyStop != null) {
      widget.onEmergencyStop!(stoppedSession);
    } else if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop(
        AlarmRingResult(
          action: AlarmRingAction.emergencyStopped,
          session: stoppedSession,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final alarm = _session.alarm;
    final challenges = _session.orderedChallenges;

    return Scaffold(
      backgroundColor: WakeQuestColors.canvas,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Top live status strip
                  Row(
                    children: [
                      BrutalTag(
                        key: const Key('ring-status-badge'),
                        icon: Icons.notifications_active_rounded,
                        label: alarm.quickAlarm
                            ? 'ALARM CEPAT BERBUNYI'
                            : 'ALARM BERBUNYI',
                        color: WakeQuestColors.popYellow,
                      ),
                      const Spacer(),
                      BrutalTag(
                        key: const Key('ring-audio-status-badge'),
                        icon: _session.isSoundPlaying
                            ? Icons.volume_up_rounded
                            : Icons.volume_off_rounded,
                        label: '${_session.currentVolumePercent}%',
                        color: WakeQuestColors.popLime,
                      ),
                    ],
                  ),
                  if (!_fullScreenGranted && !_fallbackDismissed) ...[
                    const SizedBox(height: 12),
                    FullScreenPermissionFallbackCard(
                      alarmLabel: alarm.displayLabel,
                      formattedTime: AlarmRingSession.formatClockHm(_now),
                      onOpenSettings: _handleRequestFullScreenPermission,
                      onDismiss: () => setState(() => _fallbackDismissed = true),
                    ),
                  ],
                  const SizedBox(height: 16),

                  // Giant clock & alarm identity hero folder card
                  BrutalFolderCard(
                    key: const Key('ring-clock-hero'),
                    tabColor: alarm.quickAlarm
                        ? WakeQuestColors.popGreen
                        : WakeQuestColors.popYellow,
                    tabLabel: alarm.quickAlarm ? 'QUICK ALARM' : 'WAKEQUEST',
                    bodyColor: WakeQuestColors.card,
                    padding: const EdgeInsets.fromLTRB(20, 22, 20, 22),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Text(
                              AlarmRingSession.formatClockHm(_now),
                              key: const Key('ring-clock-time'),
                              style: const TextStyle(
                                fontSize: 64,
                                height: 1.0,
                                fontWeight: FontWeight.w900,
                                letterSpacing: -2.5,
                                color: WakeQuestColors.ink,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: WakeQuestColors.popYellow,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: WakeQuestColors.ink,
                                  width: 1.8,
                                ),
                              ),
                              child: Text(
                                ':${AlarmRingSession.formatSeconds(_now)}',
                                key: const Key('ring-clock-seconds'),
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w900,
                                  color: WakeQuestColors.ink,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          AlarmRingSession.formatDateIndonesian(_now),
                          key: const Key('ring-date-label'),
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: WakeQuestColors.inkMuted,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: WakeQuestColors.surfaceTint,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: WakeQuestColors.ink,
                              width: 1.8,
                            ),
                          ),
                          child: Column(
                            children: [
                              Text(
                                alarm.displayLabel,
                                key: const Key('ring-alarm-label'),
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w900,
                                  color: WakeQuestColors.ink,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                alignment: WrapAlignment.center,
                                children: [
                                  BrutalTag(
                                    icon: Icons.music_note_rounded,
                                    label: _session.soundLabel,
                                    color: WakeQuestColors.card,
                                  ),
                                  BrutalTag(
                                    icon: Icons.vibration_rounded,
                                    label: _session.vibrationLabel,
                                    color: WakeQuestColors.card,
                                  ),
                                  if (alarm.gentleWakeEnabled)
                                    BrutalTag(
                                      icon: Icons.trending_up_rounded,
                                      label:
                                          'Gentle ${alarm.volumeStart}%→${alarm.volumeMax}%',
                                      color: WakeQuestColors.popPeach,
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Gentle Wake live volume ramp panel
                  GentleWakePanel(
                    gentleWakeEnabled: alarm.gentleWakeEnabled,
                    volumeStart: alarm.volumeStart,
                    volumeMax: alarm.volumeMax,
                    currentVolumePercent: _session.currentVolumePercent,
                    isRampPaused: _isRampPaused,
                    onStepVolume: () => _stepGentleWakeVolume(10),
                    onToggleRampPause: _toggleRampPause,
                  ),
                  if (alarm.wakeupCheckDelayMin > 0) ...[
                    const SizedBox(height: 12),
                    BrutalBox(
                      key: const Key('ring-wakeup-check-banner'),
                      color: WakeQuestColors.card,
                      radius: 14,
                      shadowOffset: const Offset(3, 3),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      child: Row(
                        children: [
                          const BrutalIconSquare(
                            icon: Icons.verified_user_rounded,
                            color: WakeQuestColors.popLime,
                            size: 34,
                            iconSize: 18,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Wake-up Check aktif (+${alarm.wakeupCheckDelayMin} menit)',
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                color: WakeQuestColors.ink,
                              ),
                            ),
                          ),
                          OutlinedButton(
                            key: const Key('ring-wakeup-check-preview-button'),
                            onPressed: _openWakeUpCheckPreview,
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              minimumSize: const Size(0, 34),
                            ),
                            child: const Text(
                              'Uji Cek',
                              style: TextStyle(fontSize: 11.5),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),

                  // Challenge queue summary card
                  BrutalFolderCard(
                    key: const Key('ring-challenge-summary'),
                    tabColor: challenges.isNotEmpty
                        ? WakeQuestColors.popPurple
                        : WakeQuestColors.popLime,
                    tabLabel: challenges.isNotEmpty
                        ? '${challenges.length} TANTANGAN'
                        : 'BEBAS TANTANGAN',
                    padding: const EdgeInsets.all(14),
                    child: challenges.isEmpty
                        ? const Row(
                            children: [
                              BrutalIconSquare(
                                icon: Icons.check_circle_outline_rounded,
                                color: WakeQuestColors.popLime,
                                size: 38,
                                iconSize: 20,
                              ),
                              SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  'Alarm ini tidak memerlukan tantangan. Ketuk tombol utama untuk mematikan.',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: WakeQuestColors.ink,
                                  ),
                                ),
                              ),
                            ],
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Selesaikan urutan tantangan untuk mematikan alarm:',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: WakeQuestColors.inkMuted,
                                ),
                              ),
                              const SizedBox(height: 10),
                              for (var i = 0; i < challenges.length; i++) ...[
                                _ChallengeStepPreviewRow(
                                  index: i + 1,
                                  challenge: challenges[i],
                                ),
                                if (i < challenges.length - 1)
                                  const SizedBox(height: 8),
                              ],
                            ],
                          ),
                  ),
                  const SizedBox(height: 20),

                  // Primary action: Start Challenge or Direct Dismiss
                  BrutalBox(
                    key: const Key('ring-primary-action-button'),
                    color: WakeQuestColors.popYellow,
                    radius: 16,
                    shadowOffset: const Offset(4, 4),
                    onTap: _handlePrimaryAction,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 16,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          _session.hasChallenges
                              ? Icons.play_arrow_rounded
                              : Icons.alarm_off_rounded,
                          size: 24,
                          color: WakeQuestColors.ink,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          _session.hasChallenges
                              ? 'Mulai Tantangan (${_session.challengeCount})'
                              : 'Matikan Alarm',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                            color: WakeQuestColors.ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Secondary action: Bounded Smart Snooze
                  SmartSnoozeControl(
                    snoozeDurationMin: alarm.snoozeDurationMin,
                    snoozeUsed: _session.snoozeUsed,
                    snoozeMax: alarm.snoozeMax,
                    now: _now,
                    onSnooze: _handleSnooze,
                  ),
                  const SizedBox(height: 12),

                  // Always-accessible Emergency Stop (never blocked by challenges)
                  EmergencyStopControl(
                    alarmLabel: alarm.displayLabel,
                    onConfirmedEmergencyStop: _handleEmergencyStop,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ChallengeStepPreviewRow extends StatelessWidget {
  const _ChallengeStepPreviewRow({
    required this.index,
    required this.challenge,
  });

  final int index;
  final AlarmChallengeConfig challenge;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: WakeQuestColors.canvas,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: WakeQuestColors.ink, width: 1.6),
      ),
      child: Row(
        children: [
          Container(
            width: 24,
            height: 24,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: WakeQuestColors.popYellow,
              borderRadius: BorderRadius.circular(7),
              border: Border.all(color: WakeQuestColors.ink, width: 1.5),
            ),
            child: Text(
              '$index',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w900,
                color: WakeQuestColors.ink,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              challenge.type.label,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: WakeQuestColors.ink,
              ),
            ),
          ),
          BrutalTag(
            label: challenge.difficulty.label,
            color: WakeQuestColors.popPeach,
          ),
        ],
      ),
    );
  }
}
