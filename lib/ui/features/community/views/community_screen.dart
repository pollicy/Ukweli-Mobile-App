import 'package:material_ui/material_ui.dart';

import '../../../core/theme/ukweli_theme.dart';

/// Dedicated top-level page (pure UI design only) for Ukweli's online
/// Community Stories & Support Circle.
///
/// Intentionally contains NO networking, authentication, state mutation, or
/// submission logic—serves strictly as the visual blueprint for the future
/// internet-connected, login-gated community space.
class CommunityScreen extends StatelessWidget {
  const CommunityScreen({
    super.key,
    this.headerKey,
    this.composerKey,
  });

  final GlobalKey? headerKey;
  final GlobalKey? composerKey;

  static const List<_CommunityStoryPreview> _previewStories = [
    _CommunityStoryPreview(
      alias: 'Anonymous Sister',
      location: 'Kampala',
      timeAgo: '2 hours ago',
      category: 'TFGBV & Blackmail',
      title: 'Someone is threatening to leak old photos to my family group',
      excerpt:
          'After I ended a relationship two months ago, he started messaging from different numbers saying he will post private pictures in our family WhatsApp group unless I send mobile money. I have saved screenshots but I am terrified to tell anyone at home.',
      supportRequested: true,
      counsellorNotified: true,
      solidarityCount: 34,
      repliesCount: 6,
    ),
    _CommunityStoryPreview(
      alias: 'Grace A.',
      location: 'Gulu',
      timeAgo: 'Yesterday',
      category: 'Fake Account & Doxxing',
      title: 'A fake TikTok page copied my videos and posted my phone number',
      excerpt:
          'I run a small tailoring shop online. Last week someone created a look-alike account using my face, added cruel captions, and dropped my personal Airtel number in the comments. Strangers have been calling me nonstop at night.',
      supportRequested: true,
      counsellorNotified: false,
      solidarityCount: 28,
      repliesCount: 9,
    ),
    _CommunityStoryPreview(
      alias: 'Anonymous Sister',
      location: 'Mbarara',
      timeAgo: '3 days ago',
      category: 'Phone Tracking',
      title: 'How I noticed my phone location was being shared without consent',
      excerpt:
          'My partner always knew exactly where I was even when I never told him. After reading a digital safety guide, I checked my Google Maps location sharing and WhatsApp Linked Devices and found his laptop logged into my chats. Sharing this so other women check too.',
      supportRequested: false,
      counsellorNotified: false,
      solidarityCount: 61,
      repliesCount: 14,
    ),
    _CommunityStoryPreview(
      alias: 'Sarah N.',
      location: 'Wakiso',
      timeAgo: '5 days ago',
      category: 'Workplace Harassment',
      title: 'Unwanted late-night WhatsApp messages from my supervisor',
      excerpt:
          'My supervisor keeps texting personal comments after work hours and hinting my contract renewal depends on meeting him privately. I am keeping every message exported safely and looking for advice on how to report safely without losing my job.',
      supportRequested: true,
      counsellorNotified: true,
      solidarityCount: 47,
      repliesCount: 11,
    ),
  ];

  static void _noOp() {}

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final palette = context.palette;

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        UkweliSpacing.lg,
        UkweliSpacing.lg,
        UkweliSpacing.lg,
        UkweliSpacing.xxl,
      ),
      children: [
        // 1. Warm editorial Community Circle header illustration
        Container(
          width: double.infinity,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(UkweliSpacing.cardRadius),
            border: Border.all(color: colors.outlineVariant),
          ),
          clipBehavior: Clip.antiAlias,
          child: AspectRatio(
            aspectRatio: 16 / 9,
            child: Image.asset(
              'assets/images/community_header.png',
              fit: BoxFit.cover,
              semanticLabel:
                  'A circle of Ugandan women sitting together beneath a shade tree sharing stories and support.',
            ),
          ),
        ),
        const SizedBox(height: UkweliSpacing.md),

        // 2. Page Header & Online Status Banner
        Container(
          key: headerKey,
          width: double.infinity,
          padding: const EdgeInsets.all(UkweliSpacing.lg),
          decoration: BoxDecoration(
            color: colors.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(UkweliSpacing.cardRadius),
            border: Border.all(color: colors.outlineVariant),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: UkweliSpacing.sm,
                runSpacing: UkweliSpacing.xs,
                children: [
                  _StatusPill(
                    icon: Icons.wifi_rounded,
                    label: 'Requires Internet',
                    background: palette.lawTint,
                    foreground: palette.lawAccent,
                  ),
                  _StatusPill(
                    icon: Icons.lock_outline_rounded,
                    label: 'Sign In to Share',
                    background: palette.customaryTint,
                    foreground: palette.customaryAccent,
                  ),
                ],
              ),
              const SizedBox(height: UkweliSpacing.md),
              Text(
                'Community Circle',
                style: theme.textTheme.headlineMedium,
              ),
              const SizedBox(height: UkweliSpacing.xs),
              Text(
                'An online moderated space where women across Uganda share what they are going through, stand with one another, and request confidential support.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: UkweliSpacing.lg),

        // 2. Share Story & Request Support Composer Card (Visual-only UI)
        Text(
          'SHARE YOUR STORY OR REQUEST SUPPORT',
          style: theme.textTheme.labelSmall,
        ),
        const SizedBox(height: UkweliSpacing.sm),
        Container(
          key: composerKey,
          width: double.infinity,
          padding: const EdgeInsets.all(UkweliSpacing.lg),
          decoration: BoxDecoration(
            color: colors.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(UkweliSpacing.cardRadius),
            border: Border.all(color: colors.outlineVariant),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Write to the community',
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  _StatusPill(
                    icon: Icons.lock_rounded,
                    label: 'Login required',
                    background: colors.surfaceContainer,
                    foreground: colors.onSurfaceVariant,
                  ),
                ],
              ),
              const SizedBox(height: UkweliSpacing.md),
              const TextField(
                readOnly: true,
                decoration: InputDecoration(
                  hintText: 'Title (e.g. Dealing with WhatsApp threats)',
                  isDense: true,
                ),
              ),
              const SizedBox(height: UkweliSpacing.sm),
              const TextField(
                readOnly: true,
                maxLines: 3,
                decoration: InputDecoration(
                  hintText:
                      'Share what you are going through, what helped you stay safe, or the kind of support you need…',
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: UkweliSpacing.md),
              Text('TOPIC', style: theme.textTheme.labelSmall),
              const SizedBox(height: UkweliSpacing.xs),
              const Wrap(
                spacing: UkweliSpacing.xs,
                runSpacing: UkweliSpacing.xs,
                children: [
                  _StaticTopicChip(label: 'TFGBV & Online Abuse', selected: true),
                  _StaticTopicChip(label: 'Digital Privacy'),
                  _StaticTopicChip(label: 'Workplace'),
                  _StaticTopicChip(label: 'Domestic Safety'),
                  _StaticTopicChip(label: 'Recovery'),
                ],
              ),
              const SizedBox(height: UkweliSpacing.md),
              Divider(height: 1, color: colors.outlineVariant),
              const SizedBox(height: UkweliSpacing.sm),
              const _StaticToggleRow(
                icon: Icons.visibility_off_outlined,
                title: 'Post anonymously',
                subtitle: 'Show "Anonymous Sister" instead of your handle',
                value: true,
              ),
              const SizedBox(height: UkweliSpacing.xs),
              const _StaticToggleRow(
                icon: Icons.support_agent_rounded,
                title: 'Request confidential support',
                subtitle:
                    'Notify a verified support counsellor (Sauti 116 / FIDA / Pollicy)',
                value: true,
              ),
              const SizedBox(height: UkweliSpacing.md),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _noOp,
                  icon: const Icon(Icons.send_rounded, size: 18),
                  label: const Text('Post Story & Request Support'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: UkweliSpacing.xl),

        // 4. Community Stories Feed Preview (Visual-only UI)
        Row(
          children: [
            Expanded(
              child: Text(
                'COMMUNITY STORIES FEED',
                style: theme.textTheme.labelSmall,
              ),
            ),
            Text(
              'Online preview',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: UkweliSpacing.sm),
        const SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _StaticTopicChip(label: 'All Stories', selected: true),
              SizedBox(width: UkweliSpacing.xs),
              _StaticTopicChip(label: 'Support Requested'),
              SizedBox(width: UkweliSpacing.xs),
              _StaticTopicChip(label: 'TFGBV'),
              SizedBox(width: UkweliSpacing.xs),
              _StaticTopicChip(label: 'Digital Safety'),
              SizedBox(width: UkweliSpacing.xs),
              _StaticTopicChip(label: 'Workplace'),
            ],
          ),
        ),
        const SizedBox(height: UkweliSpacing.md),
        for (final story in _previewStories) ...[
          _CommunityStoryCard(story: story),
          const SizedBox(height: UkweliSpacing.md),
        ],
      ],
    );
  }
}

class _CommunityStoryPreview {
  const _CommunityStoryPreview({
    required this.alias,
    required this.location,
    required this.timeAgo,
    required this.category,
    required this.title,
    required this.excerpt,
    required this.supportRequested,
    required this.counsellorNotified,
    required this.solidarityCount,
    required this.repliesCount,
  });

  final String alias;
  final String location;
  final String timeAgo;
  final String category;
  final String title;
  final String excerpt;
  final bool supportRequested;
  final bool counsellorNotified;
  final int solidarityCount;
  final int repliesCount;
}

class _CommunityStoryCard extends StatelessWidget {
  const _CommunityStoryCard({required this.story});

  final _CommunityStoryPreview story;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final palette = context.palette;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(UkweliSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: palette.storyTint,
                  child: Icon(
                    story.alias == 'Anonymous Sister'
                        ? Icons.person_outline_rounded
                        : Icons.favorite_border_rounded,
                    size: 18,
                    color: palette.storyAccent,
                  ),
                ),
                const SizedBox(width: UkweliSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        story.alias,
                        style: theme.textTheme.titleSmall,
                      ),
                      Text(
                        '${story.location} • ${story.timeAgo}',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                _StatusPill(
                  label: story.category,
                  background: palette.storyTint,
                  foreground: palette.storyAccent,
                ),
              ],
            ),
            if (story.supportRequested) ...[
              const SizedBox(height: UkweliSpacing.sm),
              Wrap(
                spacing: UkweliSpacing.xs,
                runSpacing: UkweliSpacing.xs,
                children: [
                  _StatusPill(
                    icon: Icons.volunteer_activism_outlined,
                    label: 'Support Requested',
                    background: colors.primaryContainer,
                    foreground: colors.onPrimaryContainer,
                  ),
                  if (story.counsellorNotified)
                    _StatusPill(
                      icon: Icons.check_circle_outline_rounded,
                      label: 'Verified Counsellor Notified',
                      background: palette.successTint,
                      foreground: palette.success,
                    ),
                ],
              ),
            ],
            const SizedBox(height: UkweliSpacing.md),
            Text(
              story.title,
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: UkweliSpacing.xs),
            Text(
              story.excerpt,
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: UkweliSpacing.md),
            Divider(height: 1, color: colors.outlineVariant),
            const SizedBox(height: UkweliSpacing.sm),
            Wrap(
              spacing: UkweliSpacing.sm,
              runSpacing: UkweliSpacing.xs,
              children: [
                _ActionPill(
                  icon: Icons.favorite_border_rounded,
                  label: 'Stand with her (${story.solidarityCount})',
                ),
                _ActionPill(
                  icon: Icons.chat_bubble_outline_rounded,
                  label: 'Support notes (${story.repliesCount})',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({
    this.icon,
    required this.label,
    required this.background,
    required this.foreground,
  });

  final IconData? icon;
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
          if (icon != null) ...[
            Icon(icon, size: 13, color: foreground),
            const SizedBox(width: 5),
          ],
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

class _StaticTopicChip extends StatelessWidget {
  const _StaticTopicChip({
    required this.label,
    this.selected = false,
  });

  final String label;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: selected ? colors.primaryContainer : colors.surfaceContainer,
        borderRadius: BorderRadius.circular(UkweliSpacing.chipRadius),
        border: Border.all(
          color: selected ? colors.primary : colors.outlineVariant,
        ),
      ),
      child: Text(
        label,
        style: theme.textTheme.bodySmall?.copyWith(
          color: selected ? colors.onPrimaryContainer : colors.onSurface,
          fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
        ),
      ),
    );
  }
}

class _StaticToggleRow extends StatelessWidget {
  const _StaticToggleRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Row(
      children: [
        Icon(icon, size: 18, color: colors.primary),
        const SizedBox(width: UkweliSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: theme.textTheme.titleSmall),
              Text(subtitle, style: theme.textTheme.bodySmall),
            ],
          ),
        ),
        Switch(
          value: value,
          onChanged: (_) {},
        ),
      ],
    );
  }
}

class _ActionPill extends StatelessWidget {
  const _ActionPill({
    required this.icon,
    required this.label,
  });

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: colors.surfaceContainer,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: colors.onSurfaceVariant),
          const SizedBox(width: 5),
          Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurface,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
