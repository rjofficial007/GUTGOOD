import 'package:gutgood/core/theme/app_palette.dart';
import 'package:material_ui/material_ui.dart';

/// Represents a NOVA food processing classification group (1 to 4).
enum NovaGroup {
  unprocessed(group: 1, label: 'Unprocessed', description: 'Unprocessed or minimally processed foods', color: AppPalette.green),
  processedCulinary(group: 2, label: 'Lightly Processed', description: 'Lightly processed culinary ingredients', color: AppPalette.green500),
  processed(group: 3, label: 'Processed', description: 'Processed foods', color: AppPalette.orange),
  ultraProcessed(group: 4, label: 'Ultra-Processed', description: 'Ultra-processed food and drink products', color: AppPalette.red);

  const NovaGroup({required this.group, required this.label, required this.description, required this.color});

  final int group;
  final String label;
  final String description;
  final Color color;

  static NovaGroup? fromGroup(dynamic groupVal) {
    if (groupVal == null) return null;
    if (groupVal is NovaGroup) return groupVal;

    final str = groupVal.toString().trim().toLowerCase();
    if (str.isEmpty) return null;

    final intGroup = int.tryParse(str) ?? int.tryParse(RegExp(r'\b([1-4])\b').firstMatch(str)?.group(1) ?? '') ?? int.tryParse(RegExp('([1-4])').firstMatch(str)?.group(1) ?? '');

    if (intGroup != null) {
      switch (intGroup) {
        case 1:
          return NovaGroup.unprocessed;
        case 2:
          return NovaGroup.processedCulinary;
        case 3:
          return NovaGroup.processed;
        case 4:
          return NovaGroup.ultraProcessed;
      }
    }

    if (str.contains('ultra') || str.contains('upf')) return NovaGroup.ultraProcessed;
    if (str.contains('culinary')) return NovaGroup.processedCulinary;
    if (str.contains('unprocessed') || str.contains('minimally')) return NovaGroup.unprocessed;
    if (str.contains('processed')) return NovaGroup.processed;

    return null;
  }
}
