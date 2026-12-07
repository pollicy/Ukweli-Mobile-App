import 'package:material_ui/material_ui.dart';

import '../../../core/theme/ukweli_theme.dart';

/// Pure UI-only modal sheet opened from the top navigation bar Account button.
///
/// Intentionally contains NO real authentication, network calls, or local
/// account persistence—provides the visual layout for creating an anonymous
/// community account or signing in to share stories and request support.
class AccountPreviewSheet extends StatelessWidget {
  const AccountPreviewSheet({super.key});

  static void _noOp() {}

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerLowest,
      builder: (_) => const AccountPreviewSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final palette = context.palette;

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.86,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            UkweliSpacing.xl,
            UkweliSpacing.xs,
            UkweliSpacing.xl,
            UkweliSpacing.xxl,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Wrap(
                spacing: UkweliSpacing.sm,
                runSpacing: UkweliSpacing.xs,
                children: [
                  _SheetPill(
                    icon: Icons.wifi_rounded,
                    label: 'Requires Internet',
                    background: palette.lawTint,
                    foreground: palette.lawAccent,
                  ),
                  _SheetPill(
                    icon: Icons.visibility_off_outlined,
                    label: 'Anonymous Friendly',
                    background: palette.storyTint,
                    foreground: palette.storyAccent,
                  ),
                ],
              ),
              const SizedBox(height: UkweliSpacing.md),
              Text(
                'Community Account',
                style: theme.textTheme.headlineSmall,
              ),
              const SizedBox(height: UkweliSpacing.xs),
              Text(
                'Create a private account with an anonymous handle to share stories in Community Circle and request confidential support.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: UkweliSpacing.lg),

              // Create New Account section (UI-only)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(UkweliSpacing.lg),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(UkweliSpacing.cardRadius),
                  border: Border.all(
                    color: colors.primary.withValues(alpha: 0.35),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'CREATE A NEW ACCOUNT',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colors.primary,
                      ),
                    ),
                    const SizedBox(height: UkweliSpacing.md),
                    const TextField(
                      readOnly: true,
                      decoration: InputDecoration(
                        prefixIcon:
                            Icon(Icons.alternate_email_rounded, size: 20),
                        hintText: 'Choose an anonymous handle (e.g. Hope_UG)',
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: UkweliSpacing.sm),
                    const TextField(
                      readOnly: true,
                      decoration: InputDecoration(
                        prefixIcon: Icon(Icons.phone_outlined, size: 20),
                        hintText: 'Phone number or email (kept private)',
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: UkweliSpacing.sm),
                    const TextField(
                      readOnly: true,
                      obscureText: true,
                      decoration: InputDecoration(
                        prefixIcon: Icon(Icons.key_outlined, size: 20),
                        hintText: 'Create a secret passphrase',
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: UkweliSpacing.md),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _noOp,
                        icon: const Icon(Icons.person_add_outlined, size: 18),
                        label: const Text('Create Anonymous Account'),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: UkweliSpacing.lg),

              // Existing Account Sign-In section (UI-only)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(UkweliSpacing.lg),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(UkweliSpacing.cardRadius),
                  border: Border.all(color: colors.outlineVariant),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'ALREADY HAVE AN ACCOUNT?',
                      style: theme.textTheme.labelSmall,
                    ),
                    const SizedBox(height: UkweliSpacing.sm),
                    Text(
                      'Sign in to continue posting, edit or delete your stories, or view private counsellor responses.',
                      style: theme.textTheme.bodySmall,
                    ),
                    const SizedBox(height: UkweliSpacing.md),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: _noOp,
                        icon: const Icon(Icons.login_rounded, size: 18),
                        label: const Text('Sign In'),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: UkweliSpacing.md),
              Row(
                children: [
                  Icon(
                    Icons.shield_outlined,
                    size: 15,
                    color: palette.storyAccent,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Your real name is never shown publicly. Offline Ask, Support, and Library work without an account.',
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SheetPill extends StatelessWidget {
  const _SheetPill({
    required this.icon,
    required this.label,
    required this.background,
    required this.foreground,
  });

  final IconData icon;
  final String label;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: foreground),
          const SizedBox(width: 5),
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: foreground,
              letterSpacing: 0.2,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
