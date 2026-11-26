import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/app/widgets/brutal_widgets.dart';

class EmptyAlarmState extends StatelessWidget {
  const EmptyAlarmState({
    super.key,
    required this.isFiltered,
    required this.filterLabel,
    required this.onResetFilter,
    required this.onCreateAlarm,
    required this.onCreateQuickAlarm,
  });

  final bool isFiltered;
  final String filterLabel;
  final VoidCallback onResetFilter;
  final VoidCallback onCreateAlarm;
  final VoidCallback onCreateQuickAlarm;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
      child: Center(
        child: BrutalFolderCard(
          tabColor: WakeQuestColors.popPurple,
          tabLabel: isFiltered ? 'FILTER KOSONG' : 'MULAI',
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 26),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              BrutalIconSquare(
                icon: isFiltered
                    ? Icons.filter_list_off_rounded
                    : Icons.alarm_add_rounded,
                color: WakeQuestColors.popYellow,
                size: 62,
                iconSize: 30,
              ),
              const SizedBox(height: 18),
              Text(
                isFiltered
                    ? 'Tidak ada alarm di filter "$filterLabel"'
                    : 'Belum ada alarm tersimpan',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: WakeQuestColors.ink,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                isFiltered
                    ? 'Ubah filter untuk melihat seluruh jadwal alarm atau buat alarm baru sesuai kebutuhanmu.'
                    : 'Buat Smart Alarm dengan tantangan bangun interaktif atau gunakan Quick Alarm untuk pengingat cepat. Semua tersimpan 100% lokal di perangkat.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 13,
                  color: WakeQuestColors.inkMuted,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 20),
              if (isFiltered)
                OutlinedButton.icon(
                  key: const Key('empty-reset-filter-button'),
                  onPressed: onResetFilter,
                  icon: const Icon(Icons.restart_alt_rounded, size: 18),
                  label: const Text('Tampilkan Semua Alarm'),
                )
              else
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  alignment: WrapAlignment.center,
                  children: [
                    FilledButton.icon(
                      key: const Key('empty-create-alarm-button'),
                      onPressed: onCreateAlarm,
                      icon: const Icon(Icons.add_alarm_rounded, size: 18),
                      label: const Text('Buat Alarm Pertama'),
                    ),
                    OutlinedButton.icon(
                      key: const Key('empty-quick-alarm-button'),
                      onPressed: onCreateQuickAlarm,
                      icon: const Icon(Icons.bolt_rounded, size: 18),
                      label: const Text('Coba Quick Alarm'),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
