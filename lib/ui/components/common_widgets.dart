import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

enum PillTone { ok, warn, danger, mute }

class StatusPill extends StatelessWidget {
  final String text;
  final PillTone tone;

  const StatusPill({super.key, required this.text, required this.tone});

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (tone) {
      PillTone.ok => (AlMudirColors.okBg, AlMudirColors.okFg),
      PillTone.warn => (AlMudirColors.warnBg, AlMudirColors.warnFg),
      PillTone.danger => (AlMudirColors.dangerBg, AlMudirColors.dangerFg),
      PillTone.mute => (AlMudirColors.muteBg, AlMudirColors.muteFg),
    };
    final prefix = tone == PillTone.mute ? '○ ' : '● ';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        '$prefix$text',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: fg,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class KpiCard extends StatelessWidget {
  final String title;
  final String value;
  final Color valueColor;

  const KpiCard({
    super.key,
    required this.title,
    required this.value,
    this.valueColor = AlMudirColors.text,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AlMudirColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AlMudirColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, color: AlMudirColors.textMuted),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: valueColor,
            ),
          ),
        ],
      ),
    );
  }
}

class DropdownSelector<T> extends StatelessWidget {
  final String label;
  final List<T> items;
  final T? selectedItem;
  final String Function(T) itemLabel;
  final ValueChanged<T> onItemSelected;

  const DropdownSelector({
    super.key,
    required this.label,
    required this.items,
    required this.selectedItem,
    required this.itemLabel,
    required this.onItemSelected,
  });

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<T>(
      initialValue: items.contains(selectedItem) ? selectedItem : null,
      isExpanded: true,
      decoration: InputDecoration(labelText: label),
      items: items.map((item) {
        return DropdownMenuItem<T>(
          value: item,
          child: Text(
            itemLabel(item),
            overflow: TextOverflow.ellipsis,
          ),
        );
      }).toList(),
      onChanged: (val) {
        if (val != null) onItemSelected(val);
      },
    );
  }
}
