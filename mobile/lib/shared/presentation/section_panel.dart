import 'package:flutter/material.dart';

/// A single boundary for related content; headings mark the group's extent.
class SectionPanel extends StatelessWidget {
  const SectionPanel({super.key, this.title, required this.child});
  final String? title;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final foreground = colors.onSurface;
    final contentTheme = theme.copyWith(
      textTheme: theme.textTheme.apply(
        bodyColor: foreground,
        displayColor: foreground,
      ),
    );
    return Semantics(
      container: true,
      child: Card(
        color: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(4),
          side: BorderSide(color: colors.outlineVariant),
        ),
        child: Theme(
          data: contentTheme,
          child: DefaultTextStyle.merge(
            style: TextStyle(color: foreground),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (title != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 16,
                    ),
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(color: colors.outlineVariant),
                      ),
                    ),
                    child: Semantics(
                      header: true,
                      child: Text(
                        title!,
                        style: contentTheme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                Padding(padding: const EdgeInsets.all(20), child: child),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
