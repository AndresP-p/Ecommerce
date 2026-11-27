import 'package:flutter/material.dart';

import '../../../../shared/presentation/app_motion.dart';

/// Labelled editorial action. Only the glyph scales; the touch target stays stable.
class MediaAction extends StatefulWidget {
  const MediaAction({
    super.key,
    required this.icon,
    required this.label,
    this.caption,
    this.compact = false,
    required this.onPressed,
  });
  final IconData icon;
  final String label;
  final String? caption;
  final bool compact;
  final VoidCallback onPressed;
  @override
  State<MediaAction> createState() => _MediaActionState();
}

class _MediaActionState extends State<MediaAction> {
  bool _pressed = false;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Listener(
      onPointerDown: (_) => setState(() => _pressed = true),
      onPointerUp: (_) => setState(() => _pressed = false),
      onPointerCancel: (_) => setState(() => _pressed = false),
      child: Tooltip(
        message: widget.label,
        child: TextButton(
          onPressed: widget.onPressed,
          style: TextButton.styleFrom(
            minimumSize: const Size(48, 48),
            foregroundColor: colors.primary,
            backgroundColor: Colors.transparent,
            padding: EdgeInsets.symmetric(
              horizontal: widget.compact ? 2 : 6,
              vertical: 4,
            ),
            textStyle: Theme.of(context).textTheme.labelMedium
                ?.copyWith(fontWeight: FontWeight.w600),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedScale(
                scale: _pressed && !MediaQuery.disableAnimationsOf(context)
                    ? 0.88
                    : 1,
                duration: AppMotion.feedback(context),
                curve: Curves.easeOutCubic,
                child: Icon(widget.icon, size: widget.compact ? 17 : 20),
              ),
              if (widget.caption != null) ...[
                const SizedBox(width: 4),
                Text(widget.caption!),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
