import 'package:material_ui/material_ui.dart';
import 'package:wakequest/core/models/alarm_challenge.dart';

enum QrPhotoTab {
  qr,
  photo,
}

class QrTargetDraft {
  const QrTargetDraft({
    this.id = 0,
    required this.label,
    required this.qrValue,
    this.locationHint = '',
    this.registeredAt,
  });

  final int id;
  final String label;
  final String qrValue;
  final String locationHint;
  final DateTime? registeredAt;

  bool get isValid => qrValue.trim().isNotEmpty;

  String get displayLabel => label.trim().isEmpty ? 'QR Code Terdaftar' : label.trim();

  String get maskedPreview {
    final trimmed = qrValue.trim();
    if (trimmed.length <= 24) return trimmed;
    return '${trimmed.substring(0, 14)}…${trimmed.substring(trimmed.length - 8)}';
  }

  QrTargetDraft copyWith({
    int? id,
    String? label,
    String? qrValue,
    String? locationHint,
    DateTime? registeredAt,
  }) {
    return QrTargetDraft(
      id: id ?? this.id,
      label: label ?? this.label,
      qrValue: qrValue ?? this.qrValue,
      locationHint: locationHint ?? this.locationHint,
      registeredAt: registeredAt ?? this.registeredAt,
    );
  }

  static const List<QrTargetDraft> sampleTemplates = [
    QrTargetDraft(
      id: 1,
      label: 'QR Kamar Mandi',
      qrValue: 'WAKEQUEST-QR-BATHROOM-01',
      locationHint: 'Tempel di cermin wastafel',
    ),
    QrTargetDraft(
      id: 2,
      label: 'QR Meja Kerja',
      qrValue: 'WAKEQUEST-QR-DESK-02',
      locationHint: 'Tempel di sudut monitor',
    ),
    QrTargetDraft(
      id: 3,
      label: 'QR Dispenser Dapur',
      qrValue: 'WAKEQUEST-QR-KITCHEN-03',
      locationHint: 'Bantu langsung minum air putih',
    ),
  ];
}

class PhotoObjectOption {
  const PhotoObjectOption({
    required this.targetLabel,
    required this.displayName,
    required this.category,
    required this.icon,
    required this.tip,
  });

  final String targetLabel;
  final String displayName;
  final String category;
  final IconData icon;
  final String tip;
}

class PhotoTargetDraft {
  const PhotoTargetDraft({
    this.id = 0,
    required this.targetLabel,
    required this.displayName,
    this.confidenceThreshold = 0.65,
    this.modelKey = 'mlkit_default',
  });

  final int id;
  final String targetLabel;
  final String displayName;
  final double confidenceThreshold;
  final String modelKey;

  int get confidencePercent => (confidenceThreshold * 100).round();

  PhotoTargetDraft copyWith({
    int? id,
    String? targetLabel,
    String? displayName,
    double? confidenceThreshold,
    String? modelKey,
  }) {
    return PhotoTargetDraft(
      id: id ?? this.id,
      targetLabel: targetLabel ?? this.targetLabel,
      displayName: displayName ?? this.displayName,
      confidenceThreshold: confidenceThreshold ?? this.confidenceThreshold,
      modelKey: modelKey ?? this.modelKey,
    );
  }

  static const List<PhotoObjectOption> offlineCatalog = [
    PhotoObjectOption(
      targetLabel: 'cup',
      displayName: 'Cangkir / Gelas',
      category: 'Dapur',
      icon: Icons.coffee_rounded,
      tip: 'Arahkan ke gelas minum atau mug kopi di dapur.',
    ),
    PhotoObjectOption(
      targetLabel: 'toothbrush',
      displayName: 'Sikat Gigi',
      category: 'Kamar Mandi',
      icon: Icons.clean_hands_rounded,
      tip: 'Foto sikat gigi di dekat wastafel kamar mandi.',
    ),
    PhotoObjectOption(
      targetLabel: 'bottle',
      displayName: 'Botol Air',
      category: 'Hidratasi',
      icon: Icons.water_drop_rounded,
      tip: 'Cocok untuk kebiasaan langsung minum air saat bangun.',
    ),
    PhotoObjectOption(
      targetLabel: 'laptop',
      displayName: 'Laptop / Meja',
      category: 'Kerja',
      icon: Icons.laptop_mac_rounded,
      tip: 'Foto laptop di meja belajar atau ruang kerja.',
    ),
    PhotoObjectOption(
      targetLabel: 'book',
      displayName: 'Buku',
      category: 'Belajar',
      icon: Icons.menu_book_rounded,
      tip: 'Arahkan kamera ke buku bacaan pagi di rak atau meja.',
    ),
    PhotoObjectOption(
      targetLabel: 'shoe',
      displayName: 'Sepatu Lari',
      category: 'Olahraga',
      icon: Icons.directions_run_rounded,
      tip: 'Pas untuk pemicu olahraga pagi setelah alarm mati.',
    ),
    PhotoObjectOption(
      targetLabel: 'plant',
      displayName: 'Tanaman',
      category: 'Teras',
      icon: Icons.local_florist_rounded,
      tip: 'Keluar kamar sebentar dan foto tanaman di teras.',
    ),
  ];

  static PhotoTargetDraft defaultTarget() => const PhotoTargetDraft(
        targetLabel: 'cup',
        displayName: 'Cangkir / Gelas',
        confidenceThreshold: 0.65,
      );
}

class QrPhotoSetupResult {
  const QrPhotoSetupResult({
    required this.activeTab,
    required this.qrTarget,
    required this.photoTarget,
    required this.fallbackType,
    required this.cameraPermissionGranted,
  });

  final QrPhotoTab activeTab;
  final QrTargetDraft? qrTarget;
  final PhotoTargetDraft photoTarget;
  final ChallengeType fallbackType;
  final bool cameraPermissionGranted;
}
