import 'package:flutter/material.dart';

/// Shared curated icons, color swatches, and parsing helpers for categories.
class CategoryVisuals {
  CategoryVisuals._();

  static const String noIconKey = 'none';
  static const String defaultColorHex = '#378ADD';

  static const List<({String key, String label, IconData icon})> curatedIcons = [
    (key: 'restaurant', label: 'Makan', icon: Icons.restaurant),
    (key: 'coffee', label: 'Kopi', icon: Icons.coffee),
    (key: 'directions_car', label: 'Transport', icon: Icons.directions_car),
    (key: 'shopping_bag', label: 'Belanja', icon: Icons.shopping_bag),
    (key: 'local_laundry_service', label: 'Laundry', icon: Icons.local_laundry_service),
    (key: 'home', label: 'Rumah', icon: Icons.home),
    (key: 'bolt', label: 'Tagihan', icon: Icons.bolt),
    (key: 'medical_services', label: 'Kesehatan', icon: Icons.medical_services),
    (key: 'school', label: 'Pendidikan', icon: Icons.school),
    (key: 'sports_esports', label: 'Hiburan', icon: Icons.sports_esports),
    (key: 'flight', label: 'Travel', icon: Icons.flight),
    (key: 'pets', label: 'Hewan', icon: Icons.pets),
    (key: 'card_giftcard', label: 'Hadiah', icon: Icons.card_giftcard),
    (key: 'savings', label: 'Tabungan', icon: Icons.savings),
    (key: 'work', label: 'Kerja', icon: Icons.work),
    (key: 'movie', label: 'Film', icon: Icons.movie),
    (key: 'fitness_center', label: 'Olahraga', icon: Icons.fitness_center),
    (key: 'more_horiz', label: 'Lainnya', icon: Icons.more_horiz),
  ];

  static const List<String> curatedColors = [
    '#EF9F27',
    '#378ADD',
    '#1D9E75',
    '#D4537E',
    '#8B5CF6',
    '#EF4444',
    '#14B8A6',
    '#F97316',
    '#6366F1',
    '#64748B',
  ];

  static final Map<String, IconData> _iconMap = {
    for (final entry in curatedIcons) entry.key: entry.icon,
    'local_hospital': Icons.local_hospital,
  };

  /// Returns the [IconData] for [name], or `null` when [name] represents no icon.
  static IconData? iconFromString(String? name) {
    if (name == null || name.isEmpty || name == noIconKey) {
      return null;
    }
    return _iconMap[name] ?? Icons.category;
  }

  static Color hexToColor(String hex) {
    try {
      return Color(int.parse(hex.replaceFirst('#', '0xFF')));
    } catch (_) {
      return Colors.grey;
    }
  }

  static String colorToHex(Color color) {
    final r = (color.r * 255).round().clamp(0, 255);
    final g = (color.g * 255).round().clamp(0, 255);
    final b = (color.b * 255).round().clamp(0, 255);
    return '#'
        '${r.toRadixString(16).padLeft(2, '0')}'
        '${g.toRadixString(16).padLeft(2, '0')}'
        '${b.toRadixString(16).padLeft(2, '0')}'
        .toUpperCase();
  }
}
