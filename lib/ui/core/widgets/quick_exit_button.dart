import 'package:material_ui/material_ui.dart';

import '../theme/ukweli_theme.dart';

/// Discreet, always-reachable Quick Exit control.
///
/// Immediately wipes the ephemeral in-memory conversation, halts any active
/// voice playback or recording, and clears the screen so a woman on a shared
/// phone stays protected.
class QuickExitButton extends StatelessWidget {
  const QuickExitButton({super.key, required this.onQuickExit});

  final VoidCallback onQuickExit;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final theme = Theme.of(context);

    return Semantics(
      button: true,
      label: 'Quick Exit. Immediately clear conversation and audio.',
      child: Material(
        color: palette.quickExitTint,
        borderRadius: BorderRadius.circular(UkweliSpacing.chipRadius),
        child: InkWell(
          onTap: onQuickExit,
          borderRadius: BorderRadius.circular(UkweliSpacing.chipRadius),
          child: Container(
            constraints: const BoxConstraints(minHeight: 40, minWidth: 48),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(UkweliSpacing.chipRadius),
              border: Border.all(
                color: palette.quickExit.withValues(alpha: 0.28),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.logout_rounded,
                  size: 16,
                  color: palette.quickExit,
                ),
                const SizedBox(width: 6),
                Text(
                  'Quick Exit',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: palette.quickExit,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
