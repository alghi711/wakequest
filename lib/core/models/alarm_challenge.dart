import 'package:material_ui/material_ui.dart';

enum ChallengeType {
  math(
    code: 'MATH',
    label: 'Math',
    title: 'Math Challenge',
    description: 'Selesaikan soal matematika untuk mematikan alarm.',
    icon: Icons.calculate_rounded,
    supportsDifficulty: true,
  ),
  memory(
    code: 'MEMORY',
    label: 'Memory',
    title: 'Memory Challenge',
    description: 'Ingat urutan angka atau warna yang ditampilkan.',
    icon: Icons.grid_view_rounded,
    supportsDifficulty: true,
  ),
  puzzle(
    code: 'PUZZLE',
    label: 'Puzzle',
    title: 'Puzzle Challenge',
    description: 'Susun potongan puzzle sederhana dengan benar.',
    icon: Icons.extension_rounded,
    supportsDifficulty: true,
  ),
  typing(
    code: 'TYPING',
    label: 'Typing',
    title: 'Typing Challenge',
    description: 'Ketik ulang kalimat motivasi dengan tepat.',
    icon: Icons.keyboard_rounded,
    supportsDifficulty: true,
  ),
  qr(
    code: 'QR',
    label: 'QR Scan',
    title: 'QR Challenge',
    description: 'Pindai QR Code yang sudah didaftarkan sebelumnya.',
    icon: Icons.qr_code_scanner_rounded,
    supportsDifficulty: false,
  ),
  photo(
    code: 'PHOTO',
    label: 'Foto',
    title: 'Photo Challenge',
    description: 'Foto objek tertentu dengan pengenalan gambar lokal.',
    icon: Icons.photo_camera_rounded,
    supportsDifficulty: false,
  );

  const ChallengeType({
    required this.code,
    required this.label,
    required this.title,
    required this.description,
    required this.icon,
    required this.supportsDifficulty,
  });

  final String code;
  final String label;
  final String title;
  final String description;
  final IconData icon;
  final bool supportsDifficulty;

  static ChallengeType fromCode(String code) {
    final normalized = code.trim().toUpperCase();
    for (final value in ChallengeType.values) {
      if (value.code == normalized) return value;
    }
    return ChallengeType.math;
  }
}

enum ChallengeDifficulty {
  easy(code: 'EASY', label: 'Mudah'),
  medium(code: 'MEDIUM', label: 'Sedang'),
  hard(code: 'HARD', label: 'Sulit');

  const ChallengeDifficulty({
    required this.code,
    required this.label,
  });

  final String code;
  final String label;

  static ChallengeDifficulty fromCode(String code) {
    final normalized = code.trim().toUpperCase();
    for (final value in ChallengeDifficulty.values) {
      if (value.code == normalized) return value;
    }
    return ChallengeDifficulty.medium;
  }
}

class AlarmChallengeConfig {
  const AlarmChallengeConfig({
    required this.id,
    required this.type,
    this.difficulty = ChallengeDifficulty.medium,
    required this.sequenceOrder,
    this.isRequired = true,
    this.config = const <String, dynamic>{},
  });

  final int id;
  final ChallengeType type;
  final ChallengeDifficulty difficulty;
  final int sequenceOrder;
  final bool isRequired;
  final Map<String, dynamic> config;

  String get badgeLabel {
    if (type.supportsDifficulty) {
      return '${type.label} · ${difficulty.label}';
    }
    return type.label;
  }

  AlarmChallengeConfig copyWith({
    int? id,
    ChallengeType? type,
    ChallengeDifficulty? difficulty,
    int? sequenceOrder,
    bool? isRequired,
    Map<String, dynamic>? config,
  }) {
    return AlarmChallengeConfig(
      id: id ?? this.id,
      type: type ?? this.type,
      difficulty: difficulty ?? this.difficulty,
      sequenceOrder: sequenceOrder ?? this.sequenceOrder,
      isRequired: isRequired ?? this.isRequired,
      config: config ?? this.config,
    );
  }
}
