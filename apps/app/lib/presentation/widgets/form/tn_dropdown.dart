import 'package:material_ui/material_ui.dart';
import 'package:team_notes/presentation/styling/spacing_styles.dart';
import 'package:team_notes/presentation/styling/text_style_context.dart';
import 'package:team_notes/presentation/styling/tn_theme.dart';

class TnDropdown<T> extends StatelessWidget {
  const TnDropdown({super.key, required this.label, required this.value, required this.items, required this.itemLabel, required this.onChanged});

  final String label;
  final T value;
  final List<T> items;
  final String Function(T item) itemLabel;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: context.textStyle.labelLarge?.copyWith(color: context.color.onSurface)),
        const SizedBox(height: SpacingStyles.smallSpacing),
        DropdownButtonFormField<T>(
          initialValue: value,
          items: [for (final item in items) DropdownMenuItem<T>(value: item, child: Text(itemLabel(item)))],
          onChanged: (selected) {
            if (selected != null) onChanged(selected);
          },
        ),
      ],
    );
  }
}
