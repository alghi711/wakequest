import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/app/widgets/brutal_widgets.dart';
import 'package:wakequest/core/models/alarm_challenge.dart';
import 'package:wakequest/features/challenges/models/challenge_combination_draft.dart';
import 'package:wakequest/features/challenges/presentation/challenge_combination_page.dart';
import 'package:wakequest/features/qr_photo/models/qr_photo_config.dart';
import 'package:wakequest/features/qr_photo/presentation/qr_photo_setup_page.dart';

class ChallengeSequenceSection extends StatelessWidget {
  const ChallengeSequenceSection({
    super.key,
    required this.challenges,
    required this.onChanged,
  });

  final List<AlarmChallengeConfig> challenges;
  final ValueChanged<List<AlarmChallengeConfig>> onChanged;

  static Color _colorForType(ChallengeType type) {
    switch (type) {
      case ChallengeType.math:
        return WakeQuestColors.popYellow;
      case ChallengeType.memory:
        return WakeQuestColors.popPurple;
      case ChallengeType.puzzle:
        return WakeQuestColors.popLime;
      case ChallengeType.typing:
        return WakeQuestColors.popPeach;
      case ChallengeType.qr:
        return WakeQuestColors.popGreen;
      case ChallengeType.photo:
        return WakeQuestColors.popPink;
    }
  }

  List<AlarmChallengeConfig> _normalize(List<AlarmChallengeConfig> items) {
    return [
      for (var i = 0; i < items.length; i++)
        items[i].copyWith(sequenceOrder: i + 1),
    ];
  }

  void _addChallenge(ChallengeType type) {
    final nextId = challenges.isEmpty
        ? 1
        : challenges.map((c) => c.id).reduce((a, b) => a > b ? a : b) + 1;
    final nextList = [
      ...challenges,
      AlarmChallengeConfig(
        id: nextId,
        type: type,
        difficulty: ChallengeDifficulty.medium,
        sequenceOrder: challenges.length + 1,
      ),
    ];
    onChanged(_normalize(nextList));
  }

  void _removeAt(int index) {
    final nextList = [...challenges]..removeAt(index);
    onChanged(_normalize(nextList));
  }

  void _move(int index, int delta) {
    final target = index + delta;
    if (target < 0 || target >= challenges.length) return;
    final nextList = [...challenges];
    final item = nextList.removeAt(index);
    nextList.insert(target, item);
    onChanged(_normalize(nextList));
  }

  void _setDifficulty(int index, ChallengeDifficulty difficulty) {
    final nextList = [...challenges];
    nextList[index] = nextList[index].copyWith(difficulty: difficulty);
    onChanged(_normalize(nextList));
  }

  void _toggleQuickCameraChallenge(ChallengeType type) {
    final existingIdx = challenges.indexWhere((c) => c.type == type);
    if (existingIdx >= 0) {
      _removeAt(existingIdx);
    } else {
      _addChallenge(type);
    }
  }

  Future<void> _openQrPhotoConfig(BuildContext context, int index) async {
    final item = challenges[index];
    final initialTab =
        item.type == ChallengeType.photo ? QrPhotoTab.photo : QrPhotoTab.qr;

    final existingQrVal = (item.config['qrValue'] as String? ?? '').trim();
    final existingQr = existingQrVal.isNotEmpty
        ? QrTargetDraft(
            label: (item.config['qrLabel'] as String? ?? '').trim(),
            qrValue: existingQrVal,
          )
        : null;

    final existingPhotoLabel =
        (item.config['targetLabel'] as String? ?? '').trim();
    final existingPhoto = existingPhotoLabel.isNotEmpty
        ? PhotoTargetDraft(
            targetLabel: existingPhotoLabel,
            displayName:
                (item.config['displayName'] as String? ?? existingPhotoLabel),
            confidenceThreshold:
                (item.config['confidenceThreshold'] as num?)?.toDouble() ??
                    0.65,
          )
        : PhotoTargetDraft.defaultTarget();

    final result = await Navigator.of(context).push<QrPhotoSetupResult>(
      MaterialPageRoute(
        builder: (_) => QrPhotoSetupPage(
          initialTab: initialTab,
          initialQrTarget: existingQr,
          initialPhotoTarget: existingPhoto,
        ),
      ),
    );
    if (result == null) return;

    final nextList = [...challenges];
    if (item.type == ChallengeType.qr && result.qrTarget != null) {
      nextList[index] = item.copyWith(
        config: <String, dynamic>{
          ...item.config,
          'qrValue': result.qrTarget!.qrValue,
          'qrLabel': result.qrTarget!.displayLabel,
          'fallbackType': result.fallbackType.code,
        },
      );
      onChanged(_normalize(nextList));
    } else if (item.type == ChallengeType.photo) {
      nextList[index] = item.copyWith(
        config: <String, dynamic>{
          ...item.config,
          'targetLabel': result.photoTarget.targetLabel,
          'displayName': result.photoTarget.displayName,
          'confidenceThreshold': result.photoTarget.confidenceThreshold,
          'fallbackType': result.fallbackType.code,
        },
      );
      onChanged(_normalize(nextList));
    }
  }

  Future<void> _openAddChallengeSheet(BuildContext context) async {
    final picked = await showModalBottomSheet<ChallengeType>(
      context: context,
      backgroundColor: WakeQuestColors.canvas,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        side: BorderSide(color: WakeQuestColors.ink, width: 2.2),
      ),
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 5,
                  decoration: BoxDecoration(
                    color: WakeQuestColors.ink,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Tambah Tantangan Bangun',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: WakeQuestColors.ink,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Kamu bisa menggabungkan beberapa tantangan berurutan. Emergency Stop tetap selalu tersedia di layar alarm.',
                style: TextStyle(
                  fontSize: 12.5,
                  color: WakeQuestColors.inkMuted,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 14),
              for (final type in ChallengeType.values) ...[
                _ChallengePickerOptionTile(
                  type: type,
                  color: _colorForType(type),
                  alreadyCount: challenges.where((c) => c.type == type).length,
                  onTap: () => Navigator.of(context).pop(type),
                ),
                const SizedBox(height: 8),
              ],
            ],
          ),
        ),
      ),
    );

    if (picked != null) {
      _addChallenge(picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (challenges.isEmpty)
          Container(
            key: const Key('challenge-empty-box'),
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: WakeQuestColors.canvas,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: WakeQuestColors.ink, width: 1.8),
            ),
            child: const Text(
              'Belum ada tantangan. Alarm akan langsung berhenti saat dimatikan. Tambahkan 1 atau beberapa tantangan berurutan.',
              style: TextStyle(
                fontSize: 12.5,
                color: WakeQuestColors.inkMuted,
                height: 1.4,
              ),
            ),
          )
        else ...[
          Text(
            challenges.length == 1
                ? '1 tantangan aktif saat alarm berbunyi:'
                : '${challenges.length} tantangan dijalankan berurutan:',
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: WakeQuestColors.inkMuted,
            ),
          ),
          const SizedBox(height: 10),
          for (var i = 0; i < challenges.length; i++) ...[
            _ChallengeSequenceCard(
              index: i,
              total: challenges.length,
              item: challenges[i],
              badgeColor: _colorForType(challenges[i].type),
              onMoveUp: i > 0 ? () => _move(i, -1) : null,
              onMoveDown: i < challenges.length - 1 ? () => _move(i, 1) : null,
              onRemove: () => _removeAt(i),
              onDifficultyChanged: (diff) => _setDifficulty(i, diff),
              onConfigureQrPhoto: (challenges[i].type == ChallengeType.qr ||
                      challenges[i].type == ChallengeType.photo)
                  ? () => _openQrPhotoConfig(context, i)
                  : null,
            ),
            if (i < challenges.length - 1) const SizedBox(height: 10),
          ],
        ],
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilterChip(
              key: const Key('toggle-qr-challenge-chip'),
              avatar: const Icon(Icons.qr_code_scanner_rounded, size: 16),
              label: const Text('Tantangan QR'),
              selected: challenges.any((c) => c.type == ChallengeType.qr),
              onSelected: (_) => _toggleQuickCameraChallenge(ChallengeType.qr),
            ),
            FilterChip(
              key: const Key('toggle-photo-challenge-chip'),
              avatar: const Icon(Icons.photo_camera_rounded, size: 16),
              label: const Text('Tantangan Foto'),
              selected: challenges.any((c) => c.type == ChallengeType.photo),
              onSelected: (_) =>
                  _toggleQuickCameraChallenge(ChallengeType.photo),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            key: const Key('add-challenge-button'),
            onPressed: () => _openAddChallengeSheet(context),
            style: OutlinedButton.styleFrom(
              backgroundColor: WakeQuestColors.surfaceTint,
              padding: const EdgeInsets.symmetric(vertical: 12),
            ),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: Text(
              challenges.isEmpty
                  ? 'Tambah Tantangan'
                  : 'Tambah Tantangan Berikutnya',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            key: const Key('open-challenge-combination-button'),
            onPressed: () async {
              final updated = await Navigator.of(context)
                  .push<List<AlarmChallengeConfig>>(
                MaterialPageRoute(
                  builder: (_) => ChallengeCombinationPage(
                    initialDraft: ChallengeCombinationDraft(
                      alarmLabel: 'Pengaturan Alarm',
                      steps: challenges,
                    ),
                  ),
                ),
              );
              if (updated != null) {
                onChanged(_normalize(updated));
              }
            },
            style: FilledButton.styleFrom(
              backgroundColor: WakeQuestColors.popPurple.withValues(alpha: 0.35),
              foregroundColor: WakeQuestColors.ink,
              padding: const EdgeInsets.symmetric(vertical: 11),
            ),
            icon: const Icon(Icons.layers_rounded, size: 18),
            label: const Text(
              'Atur Gabungan & Uji Coba',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ),
      ],
    );
  }
}

class _ChallengeSequenceCard extends StatelessWidget {
  const _ChallengeSequenceCard({
    required this.index,
    required this.total,
    required this.item,
    required this.badgeColor,
    required this.onMoveUp,
    required this.onMoveDown,
    required this.onRemove,
    required this.onDifficultyChanged,
    this.onConfigureQrPhoto,
  });

  final int index;
  final int total;
  final AlarmChallengeConfig item;
  final Color badgeColor;
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;
  final VoidCallback onRemove;
  final ValueChanged<ChallengeDifficulty> onDifficultyChanged;
  final VoidCallback? onConfigureQrPhoto;

  bool get _isCameraChallenge =>
      item.type == ChallengeType.qr || item.type == ChallengeType.photo;

  bool get _hasMissingTarget {
    if (item.type == ChallengeType.qr) {
      return (item.config['qrValue'] as String? ?? '').trim().isEmpty;
    }
    if (item.type == ChallengeType.photo) {
      return (item.config['targetLabel'] as String? ?? '').trim().isEmpty;
    }
    return false;
  }

  String get _configuredTargetSummary {
    if (item.type == ChallengeType.qr) {
      final label = (item.config['qrLabel'] as String? ?? '').trim();
      final val = (item.config['qrValue'] as String? ?? '').trim();
      return label.isNotEmpty ? 'Target: $label' : 'Target QR: $val';
    }
    final display = (item.config['displayName'] as String? ??
            item.config['targetLabel'] as String? ??
            '')
        .trim();
    final conf =
        (((item.config['confidenceThreshold'] as num?)?.toDouble() ?? 0.65) *
                100)
            .round();
    return 'Objek: $display ($conf%)';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      key: Key('challenge-step-$index'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: WakeQuestColors.canvas,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: WakeQuestColors.ink, width: 2),
        boxShadow: const [
          BoxShadow(
            color: WakeQuestColors.ink,
            offset: Offset(3, 3),
            blurRadius: 0,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              BrutalIconSquare(
                icon: item.type.icon,
                color: badgeColor,
                size: 36,
                iconSize: 18,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '#${index + 1} · ${item.type.title}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: WakeQuestColors.ink,
                      ),
                    ),
                    Text(
                      item.type.description,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: WakeQuestColors.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
              if (total > 1) ...[
                IconButton(
                  key: Key('challenge-up-$index'),
                  onPressed: onMoveUp,
                  tooltip: 'Naikkan urutan',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.arrow_upward_rounded, size: 18),
                ),
                IconButton(
                  key: Key('challenge-down-$index'),
                  onPressed: onMoveDown,
                  tooltip: 'Turunkan urutan',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.arrow_downward_rounded, size: 18),
                ),
              ],
              IconButton(
                key: Key('challenge-remove-$index'),
                onPressed: onRemove,
                tooltip: 'Hapus tantangan',
                visualDensity: VisualDensity.compact,
                icon: const Icon(
                  Icons.close_rounded,
                  size: 18,
                  color: WakeQuestColors.popPink,
                ),
              ),
            ],
          ),
          if (_isCameraChallenge) ...[
            const SizedBox(height: 10),
            if (_hasMissingTarget)
              Container(
                key: Key('challenge-empty-target-warning-$index'),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: WakeQuestColors.popPeach,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: WakeQuestColors.ink, width: 1.6),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.warning_amber_rounded,
                      size: 18,
                      color: WakeQuestColors.ink,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        item.type == ChallengeType.qr
                            ? 'Target QR belum diatur! Atur sekarang agar alarm bisa diverifikasi.'
                            : 'Objek target foto belum dipilih! Pilih objek lokal terlebih dahulu.',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: WakeQuestColors.ink,
                        ),
                      ),
                    ),
                    if (onConfigureQrPhoto != null) ...[
                      const SizedBox(width: 6),
                      FilledButton(
                        key: Key('configure-qr-photo-$index'),
                        onPressed: onConfigureQrPhoto,
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                        ),
                        child: const Text('Atur'),
                      ),
                    ],
                  ],
                ),
              )
            else
              Row(
                children: [
                  Expanded(
                    child: BrutalTag(
                      icon: Icons.check_circle_rounded,
                      label: _configuredTargetSummary,
                      color: WakeQuestColors.popGreen,
                    ),
                  ),
                  if (onConfigureQrPhoto != null) ...[
                    const SizedBox(width: 8),
                    OutlinedButton(
                      key: Key('configure-qr-photo-$index'),
                      onPressed: onConfigureQrPhoto,
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                      ),
                      child: const Text('Ubah'),
                    ),
                  ],
                ],
              ),
          ],
          if (item.type.supportsDifficulty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final diff in ChallengeDifficulty.values)
                  ChoiceChip(
                    key: Key('challenge-diff-$index-${diff.name}'),
                    label: Text(diff.label),
                    selected: item.difficulty == diff,
                    onSelected: (_) => onDifficultyChanged(diff),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _ChallengePickerOptionTile extends StatelessWidget {
  const _ChallengePickerOptionTile({
    required this.type,
    required this.color,
    required this.alreadyCount,
    required this.onTap,
  });

  final ChallengeType type;
  final Color color;
  final int alreadyCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return BrutalBox(
      key: Key('pick-challenge-${type.name}'),
      color: WakeQuestColors.card,
      radius: 14,
      shadowOffset: const Offset(3, 3),
      padding: const EdgeInsets.all(12),
      onTap: onTap,
      child: Row(
        children: [
          BrutalIconSquare(
            icon: type.icon,
            color: color,
            size: 40,
            iconSize: 20,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        type.title,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: WakeQuestColors.ink,
                        ),
                      ),
                    ),
                    if (alreadyCount > 0) ...[
                      const SizedBox(width: 6),
                      BrutalTag(
                        label: '$alreadyCount×',
                        color: WakeQuestColors.popYellow,
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  type.description,
                  style: const TextStyle(
                    fontSize: 12,
                    color: WakeQuestColors.inkMuted,
                  ),
                ),
              ],
            ),
          ),
          const Icon(
            Icons.add_circle_rounded,
            color: WakeQuestColors.ink,
          ),
        ],
      ),
    );
  }
}
