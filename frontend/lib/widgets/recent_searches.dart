import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/app_theme.dart';
import '../l10n/app_strings.dart';
import '../providers/search_history_provider.dart';

/// Chips with the last searches of one search bar (saved in secure storage).
/// Shows nothing when the history is empty.
class RecentSearches extends ConsumerWidget {
  const RecentSearches({
    super.key,
    required this.kind,
    required this.onSelect,
    this.padding = EdgeInsets.zero,
  });

  final SearchKind kind;
  final ValueChanged<String> onSelect;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history =
        ref.watch(searchHistoryProvider(kind)).valueOrNull ?? const [];
    if (history.isEmpty) return const SizedBox.shrink();
    final notifier = ref.read(searchHistoryProvider(kind).notifier);
    final c = context.colors;

    // Counts as "inside" the text field: tapping a chip keeps the keyboard
    // and the list open instead of unfocusing the field first.
    return TextFieldTapRegion(
      child: Padding(
        padding: padding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.history_rounded, size: 17, color: c.muted),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(context.l10n.recentSearches,
                      style: TextStyle(
                          color: c.muted,
                          fontWeight: FontWeight.w700,
                          fontSize: 13)),
                ),
                TextButton(
                  onPressed: notifier.clear,
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.danger,
                    visualDensity: VisualDensity.compact,
                  ),
                  child: Text(context.l10n.clearHistory),
                ),
              ],
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final term in history)
                  InputChip(
                    label: Text(term),
                    onPressed: () => onSelect(term),
                    onDeleted: () => notifier.remove(term),
                    deleteIconColor: c.muted,
                    backgroundColor: c.surface,
                    side: BorderSide(color: c.border),
                    shape: const StadiumBorder(),
                    labelStyle:
                        TextStyle(color: c.ink, fontWeight: FontWeight.w600),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
