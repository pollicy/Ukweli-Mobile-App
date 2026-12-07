import 'package:material_ui/material_ui.dart';

import '../../../../domain/models/knowledge_chunk.dart';
import '../../../core/theme/ukweli_theme.dart';
import '../../../core/widgets/pillar_badge.dart';

/// Warm, dignified starter screen introducing Ukweli on launch.
///
/// Leads into mandatory one-time Gemma 3 offline setup (or straight into
/// Ukweli if Gemma 3 is already stored on this phone).
class StarterScreen extends StatelessWidget {
  const StarterScreen({
    super.key,
    required this.isGemmaReady,
    required this.onContinue,
  });

  final bool isGemmaReady;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: UkweliSpacing.xl,
            vertical: UkweliSpacing.md,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Subtle top community attribution
              Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: colors.primary,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'POLLICY • UGANDA',
                      style: theme.textTheme.labelSmall?.copyWith(
                        letterSpacing: 1.0,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),

              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    vertical: UkweliSpacing.md,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Bespoke Afrofeminist editorial illustration
                      Container(
                        width: double.infinity,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(
                            UkweliSpacing.cardRadius,
                          ),
                          border: Border.all(color: colors.outlineVariant),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: AspectRatio(
                          aspectRatio: 16 / 10,
                          child: Image.asset(
                            'assets/images/starter_hero.jpg',
                            fit: BoxFit.cover,
                            semanticLabel:
                                'Three Ugandan women standing together in solidarity surrounded by botanical leaves and woven baskets.',
                          ),
                        ),
                      ),
                      const SizedBox(height: UkweliSpacing.lg),

                      Text(
                        'Ukweli',
                        style: theme.textTheme.headlineLarge?.copyWith(
                          fontSize: 34,
                          height: 1.12,
                        ),
                      ),
                      const SizedBox(height: UkweliSpacing.xs),
                      Text(
                        'No woman walks alone.',
                        style: theme.textTheme.headlineSmall?.copyWith(
                          color: colors.primary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: UkweliSpacing.sm),
                      Text(
                        'A private, offline-first ally for women in Uganda—supporting you on TFGBV, digital rights, physical & family safety, Ugandan law, and community wisdom.',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: UkweliSpacing.md),

                      const Wrap(
                        spacing: UkweliSpacing.sm,
                        runSpacing: UkweliSpacing.sm,
                        children: [
                          PillarBadge(pillar: KnowledgePillar.statutoryLaw),
                          PillarBadge(
                            pillar: KnowledgePillar.customaryPractice,
                          ),
                          PillarBadge(pillar: KnowledgePillar.womensStory),
                        ],
                      ),
                      const SizedBox(height: UkweliSpacing.lg),

                      Text(
                        'WHAT YOU CAN DO IN UKWELI',
                        style: theme.textTheme.labelSmall,
                      ),
                      const SizedBox(height: UkweliSpacing.sm),

                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(UkweliSpacing.lg),
                        decoration: BoxDecoration(
                          color: colors.surfaceContainerLowest,
                          borderRadius: BorderRadius.circular(
                            UkweliSpacing.cardRadius,
                          ),
                          border: Border.all(color: colors.outlineVariant),
                        ),
                        child: const Column(
                          children: [
                            _FeatureLine(
                              icon: Icons.forum_outlined,
                              title: 'Private Offline Ask Chat & Voice',
                              subtitle:
                                  'Ask by text or voice without internet about TFGBV, digital rights, physical/family abuse, and your rights—and listen to replies aloud.',
                            ),
                            SizedBox(height: 12),
                            _FeatureLine(
                              icon: Icons.fact_check_outlined,
                              title: 'Fact-Check Viral Claims (Online)',
                              subtitle:
                                  'Tap the floating Fact-Check button when online to verify WhatsApp forwards, headlines, or rumours against trusted web sources in English, French, or Kiswahili.',
                            ),
                            SizedBox(height: 12),
                            _FeatureLine(
                              icon: Icons.support_rounded,
                              title: 'Trusted Ugandan Support (Offline)',
                              subtitle:
                                  'One-tap access to free helplines, legal aid, shelters, Police CFPU, and PDPO Uganda—even without mobile data.',
                            ),
                            SizedBox(height: 12),
                            _FeatureLine(
                              icon: Icons.menu_book_outlined,
                              title: 'Community Library & Local Words',
                              subtitle:
                                  'Read or listen offline to Ugandan Acts, Pollicy & CIPESA research, women\'s stories, and Luganda, Acholi & Runyankore terms.',
                            ),
                            SizedBox(height: 12),
                            _FeatureLine(
                              icon: Icons.groups_outlined,
                              title: 'Community Stories Circle (Online)',
                              subtitle:
                                  'Read shared experiences and create an anonymous account from the top bar to share stories or request confidential support.',
                            ),
                            SizedBox(height: 12),
                            _FeatureLine(
                              icon: Icons.logout_rounded,
                              title: 'Instant Quick Exit & Local Privacy',
                              subtitle:
                                  'No account needed for offline use—tap Quick Exit anytime to clear your screen and stop audio immediately.',
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: UkweliSpacing.sm),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: onContinue,
                  icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                  iconAlignment: IconAlignment.end,
                  label: Text(
                    isGemmaReady
                        ? 'Enter Ukweli'
                        : 'Get Started — Set Up Offline',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FeatureLine extends StatelessWidget {
  const _FeatureLine({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(icon, size: 18, color: colors.primary),
        ),
        const SizedBox(width: UkweliSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: theme.textTheme.titleSmall,
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
