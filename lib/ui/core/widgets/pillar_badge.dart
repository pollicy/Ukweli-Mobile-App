import 'package:material_ui/material_ui.dart';

import '../../../domain/models/knowledge_chunk.dart';
import '../theme/ukweli_theme.dart';

/// Returns the accent color, soft background tint, and icon for a [KnowledgePillar].
({Color accent, Color tint, IconData icon}) pillarVisuals(
  BuildContext context,
  KnowledgePillar pillar,
) {
  final palette = context.palette;
  return switch (pillar) {
    KnowledgePillar.statutoryLaw => (
        accent: palette.lawAccent,
        tint: palette.lawTint,
        icon: Icons.balance_rounded,
      ),
    KnowledgePillar.customaryPractice => (
        accent: palette.customaryAccent,
        tint: palette.customaryTint,
        icon: Icons.groups_2_outlined,
      ),
    KnowledgePillar.womensStory => (
        accent: palette.storyAccent,
        tint: palette.storyTint,
        icon: Icons.record_voice_over_outlined,
      ),
  };
}

/// Compact semantic badge identifying which of Ukweli's three equal pillars a
/// card represents.
class PillarBadge extends StatelessWidget {
  const PillarBadge({super.key, required this.pillar});

  final KnowledgePillar pillar;

  @override
  Widget build(BuildContext context) {
    final visuals = pillarVisuals(context, pillar);
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: visuals.tint,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(visuals.icon, size: 14, color: visuals.accent),
          const SizedBox(width: 6),
          Text(
            pillar.shortLabel,
            style: theme.textTheme.labelSmall?.copyWith(
              color: visuals.accent,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.25,
            ),
          ),
        ],
      ),
    );
  }
}

/// Editorial card with a 3px left semantic border signaling one of Ukweli's
/// three equal knowledge pillars.
class PillarSectionCard extends StatelessWidget {
  const PillarSectionCard({
    super.key,
    required this.pillar,
    required this.body,
    this.heading,
    this.footer,
    this.trailing,
  });

  final KnowledgePillar pillar;
  final String? heading;
  final String body;
  final Widget? footer;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final visuals = pillarVisuals(context, pillar);

    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(UkweliSpacing.cardRadius),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            left: BorderSide(color: visuals.accent, width: 4),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(UkweliSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(child: PillarBadge(pillar: pillar)),
                  if (trailing != null) ...[
                    const SizedBox(width: UkweliSpacing.sm),
                    trailing!,
                  ],
                ],
              ),
              if (heading != null && heading!.isNotEmpty) ...[
                const SizedBox(height: UkweliSpacing.sm),
                Text(heading!, style: theme.textTheme.titleMedium),
              ],
              const SizedBox(height: UkweliSpacing.sm),
              Text(body, style: theme.textTheme.bodyMedium),
              if (footer != null) ...[
                const SizedBox(height: UkweliSpacing.md),
                footer!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}
