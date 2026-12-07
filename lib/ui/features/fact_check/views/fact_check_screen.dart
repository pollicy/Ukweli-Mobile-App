import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../domain/models/fact_check_models.dart';
import '../../../core/theme/ukweli_theme.dart';
import '../../../core/widgets/tts_listen_button.dart';
import '../../../core/widgets/ukweli_markdown_text.dart';
import '../view_models/fact_check_view_model.dart';

/// Online claim verification screen backed by Ukweli's streaming NDJSON
/// `/api/v1/mobile/verify` endpoint (`mobile doc.md`).
class FactCheckScreen extends StatefulWidget {
  const FactCheckScreen({
    super.key,
    required this.viewModel,
    this.headerKey,
    this.composerKey,
  });

  final FactCheckViewModel viewModel;
  final GlobalKey? headerKey;
  final GlobalKey? composerKey;

  @override
  State<FactCheckScreen> createState() => _FactCheckScreenState();
}

class _FactCheckScreenState extends State<FactCheckScreen> {
  final TextEditingController _claimController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _claimController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _submitClaim() {
    final text = _claimController.text.trim();
    if (text.isEmpty) return;
    _claimController.clear();
    widget.viewModel.verifyClaim(text);
    FocusScope.of(context).unfocus();
  }

  Future<void> _openSourceUrl(String rawUrl) async {
    final uri = Uri.tryParse(rawUrl.trim());
    if (uri == null ||
        (uri.scheme != 'https' && uri.scheme != 'http')) {
      return;
    }
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not open $rawUrl')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = widget.viewModel;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final palette = context.palette;

    return ListenableBuilder(
      listenable: vm,
      builder: (context, _) {
        final reversedItems = vm.items.reversed.toList(growable: false);

        return ListView(
          controller: _scrollController,
          padding: const EdgeInsets.fromLTRB(
            UkweliSpacing.lg,
            UkweliSpacing.lg,
            UkweliSpacing.lg,
            UkweliSpacing.xxl,
          ),
          children: [
            // Focused Fact-Check Tool Box (top input card — distinct from Ask chat)
            Container(
              key: widget.headerKey,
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
                        child: Wrap(
                          spacing: UkweliSpacing.xs,
                          runSpacing: UkweliSpacing.xs,
                          children: [
                            _BadgePill(
                              icon: Icons.wifi_rounded,
                              label: 'Online Tool',
                              background: palette.lawTint,
                              foreground: palette.lawAccent,
                            ),
                            _BadgePill(
                              icon: Icons.verified_outlined,
                              label: 'Web Verification',
                              background: palette.successTint,
                              foreground: palette.success,
                            ),
                          ],
                        ),
                      ),
                      if (vm.items.isNotEmpty)
                        IconButton(
                          onPressed: vm.clearSession,
                          tooltip: 'Clear fact-checks',
                          visualDensity: VisualDensity.compact,
                          icon: Icon(
                            Icons.delete_outline_rounded,
                            size: 20,
                            color: palette.quickExit,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: UkweliSpacing.sm),
                  Text(
                    'Verify a Rumour or Claim',
                    style: theme.textTheme.headlineSmall,
                  ),
                  const SizedBox(height: UkweliSpacing.xs),
                  Text(
                    'Paste a viral WhatsApp forward, news claim, or rumour to check if it is true or false against web sources. For private offline advice on TFGBV or digital rights, use Ask.',
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: UkweliSpacing.md),

                  if (vm.followUpTarget != null) ...[
                    Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(bottom: UkweliSpacing.sm),
                      padding: const EdgeInsets.symmetric(
                        horizontal: UkweliSpacing.md,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: colors.primaryContainer.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.reply_rounded,
                            size: 16,
                            color: colors.primary,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'Follow-up on: "${vm.followUpTarget!.claim}"',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colors.onPrimaryContainer,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          InkWell(
                            onTap: vm.clearFollowUpTarget,
                            child: Icon(
                              Icons.close_rounded,
                              size: 16,
                              color: colors.onPrimaryContainer,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  TextField(
                    key: widget.composerKey,
                    controller: _claimController,
                    minLines: 2,
                    maxLines: 4,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _submitClaim(),
                    decoration: InputDecoration(
                      hintText: vm.followUpTarget != null
                          ? 'Ask a follow-up question about this verdict…'
                          : 'Paste a WhatsApp forward, headline, or claim to check…',
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: UkweliSpacing.sm),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final lang in FactCheckLanguage.values)
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ChoiceChip(
                              label: Text(lang.label),
                              selected: vm.language == lang,
                              onSelected: (_) => vm.selectLanguage(lang),
                              visualDensity: VisualDensity.compact,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: UkweliSpacing.md),
                  SizedBox(
                    width: double.infinity,
                    child: vm.isVerifying
                        ? FilledButton.tonalIcon(
                            onPressed: vm.cancelVerification,
                            icon: const Icon(Icons.stop_rounded, size: 18),
                            label: const Text('Cancel Verification'),
                          )
                        : FilledButton.icon(
                            onPressed: _submitClaim,
                            icon:
                                const Icon(Icons.fact_check_rounded, size: 18),
                            label: Text(
                              vm.followUpTarget != null
                                  ? 'Check Follow-Up'
                                  : 'Verify Claim',
                            ),
                          ),
                  ),
                ],
              ),
            ),

            // Live NDJSON streaming progress card right below the verification box
            if (vm.isVerifying) ...[
              const SizedBox(height: UkweliSpacing.lg),
              _StreamingProgressCard(
                claim: vm.pendingClaim ?? '',
                stage: vm.currentStage,
                statusMessage: vm.statusMessage,
                queries: vm.liveQueries,
                sourcesFound: vm.sourcesFound,
                imageAnalysis: vm.liveImageAnalysis,
                onCancel: vm.cancelVerification,
              ),
            ],

            // Completed Verdict Reports (newest first right below the Verify box)
            if (reversedItems.isNotEmpty) ...[
              const SizedBox(height: UkweliSpacing.xl),
              Text(
                'VERIFICATION REPORTS',
                style: theme.textTheme.labelSmall,
              ),
              const SizedBox(height: UkweliSpacing.sm),
              for (final item in reversedItems) ...[
                _FactCheckItemCard(
                  item: item,
                  viewModel: vm,
                  onOpenSource: _openSourceUrl,
                  onFollowUp: (res) {
                    vm.startFollowUpOn(res);
                    if (_scrollController.hasClients) {
                      _scrollController.animateTo(
                        0,
                        duration: const Duration(milliseconds: 240),
                        curve: Curves.easeOutCubic,
                      );
                    }
                  },
                  onQueryEvidence: (res, ev) {
                    vm.startFollowUpOn(res);
                    final snippet = ev.point.length > 90
                        ? '${ev.point.substring(0, 90).trimRight()}…'
                        : ev.point;
                    _claimController.text = 'Tell me more about: $snippet';
                    if (_scrollController.hasClients) {
                      _scrollController.animateTo(
                        0,
                        duration: const Duration(milliseconds: 240),
                        curve: Curves.easeOutCubic,
                      );
                    }
                  },
                ),
                const SizedBox(height: UkweliSpacing.lg),
              ],
            ] else if (!vm.isVerifying) ...[
              const SizedBox(height: UkweliSpacing.xl),
              Text(
                'EXAMPLES YOU CAN VERIFY',
                style: theme.textTheme.labelSmall,
              ),
              const SizedBox(height: UkweliSpacing.sm),
              for (final sample in FactCheckViewModel.sampleClaims) ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: UkweliSpacing.sm),
                  child: InkWell(
                    onTap: () {
                      _claimController.text = sample;
                    },
                    borderRadius:
                        BorderRadius.circular(UkweliSpacing.cardRadius),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: UkweliSpacing.lg,
                        vertical: 14,
                      ),
                      decoration: BoxDecoration(
                        color: colors.surfaceContainerLowest,
                        borderRadius: BorderRadius.circular(
                          UkweliSpacing.cardRadius,
                        ),
                        border: Border.all(color: colors.outlineVariant),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              sample,
                              style: theme.textTheme.bodyMedium,
                            ),
                          ),
                          const SizedBox(width: UkweliSpacing.sm),
                          Icon(
                            Icons.north_east_rounded,
                            size: 18,
                            color: colors.primary,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ],
        );
      },
    );
  }
}

class _StreamingProgressCard extends StatelessWidget {
  const _StreamingProgressCard({
    required this.claim,
    required this.stage,
    required this.statusMessage,
    required this.queries,
    required this.sourcesFound,
    required this.imageAnalysis,
    required this.onCancel,
  });

  final String claim;
  final String stage;
  final String statusMessage;
  final List<String> queries;
  final int sourcesFound;
  final String? imageAnalysis;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final palette = context.palette;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(UkweliSpacing.lg),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(UkweliSpacing.cardRadius),
        border: Border.all(color: colors.primary.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            claim,
            style: theme.textTheme.titleSmall,
          ),
          const SizedBox(height: UkweliSpacing.md),
          Row(
            children: [
              SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  color: colors.primary,
                ),
              ),
              const SizedBox(width: UkweliSpacing.sm),
              Expanded(
                child: Text(
                  statusMessage.isNotEmpty
                      ? statusMessage
                      : 'Verifying claim…',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colors.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              TextButton(
                onPressed: onCancel,
                child: const Text('Cancel'),
              ),
            ],
          ),
          if (sourcesFound > 0) ...[
            const SizedBox(height: UkweliSpacing.xs),
            _BadgePill(
              icon: Icons.travel_explore_rounded,
              label: '$sourcesFound sources found',
              background: palette.lawTint,
              foreground: palette.lawAccent,
            ),
          ],
          if (queries.isNotEmpty) ...[
            const SizedBox(height: UkweliSpacing.sm),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final q in queries.take(4))
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: colors.surfaceContainer,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      q,
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
              ],
            ),
          ],
          if (imageAnalysis != null && imageAnalysis!.isNotEmpty) ...[
            const SizedBox(height: UkweliSpacing.sm),
            Text(
              'Image findings: $imageAnalysis',
              style: theme.textTheme.bodySmall,
            ),
          ],
        ],
      ),
    );
  }
}

class _FactCheckItemCard extends StatelessWidget {
  const _FactCheckItemCard({
    required this.item,
    required this.viewModel,
    required this.onOpenSource,
    required this.onFollowUp,
    required this.onQueryEvidence,
  });

  final FactCheckThreadItem item;
  final FactCheckViewModel viewModel;
  final ValueChanged<String> onOpenSource;
  final ValueChanged<FactCheckResult> onFollowUp;
  final void Function(FactCheckResult result, FactCheckEvidenceItem evidence)
      onQueryEvidence;

  static final RegExp _urlInTextRe = RegExp(r'https?://[^\s<>\]\)]+');

  /// Resolves an evidence item's `source` field into a clean display label and
  /// an optional clickable URL (extracting direct URLs or matching `result.sources`).
  static ({String label, String? url}) _resolveEvidenceSource(
    String rawSource,
    List<FactCheckSource> sources,
  ) {
    final trimmed = rawSource.trim();
    if (trimmed.isEmpty) return (label: '', url: null);

    final directMatch = _urlInTextRe.firstMatch(trimmed);
    if (directMatch != null) {
      final rawUrl = directMatch.group(0)!.replaceAll(RegExp(r'[.,;:!?]+$'), '');
      final domain = UkweliMarkdownText.compactUrlLabel(rawUrl);
      // Prefer a matching source title/name if one exists in `result.sources`.
      for (final s in sources) {
        if (s.url.trim() == rawUrl ||
            (s.url.isNotEmpty &&
                UkweliMarkdownText.compactUrlLabel(s.url) == domain)) {
          final friendly = s.source.isNotEmpty ? s.source : domain;
          return (label: friendly, url: rawUrl);
        }
      }
      return (label: domain, url: rawUrl);
    }

    final lower = trimmed.toLowerCase();
    for (final s in sources) {
      if (s.url.isEmpty) continue;
      final srcName = s.source.toLowerCase();
      final srcTitle = s.title.toLowerCase();
      final host = UkweliMarkdownText.compactUrlLabel(s.url).toLowerCase();
      if ((srcName.isNotEmpty &&
              (lower.contains(srcName) || srcName.contains(lower))) ||
          (srcTitle.isNotEmpty && lower.contains(srcTitle)) ||
          (host.isNotEmpty && lower.contains(host))) {
        return (label: trimmed, url: s.url);
      }
    }

    return (label: trimmed, url: null);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final palette = context.palette;

    if (item.kind == FactCheckItemKind.refusal) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(UkweliSpacing.lg),
        decoration: BoxDecoration(
          color: palette.customaryTint,
          borderRadius: BorderRadius.circular(UkweliSpacing.cardRadius),
          border: Border.all(
            color: palette.customaryAccent.withValues(alpha: 0.35),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _BadgePill(
              icon: Icons.shield_outlined,
              label: 'Cannot Verify Request',
              background: colors.surfaceContainerLowest,
              foreground: palette.customaryAccent,
            ),
            const SizedBox(height: UkweliSpacing.sm),
            Text(item.claim, style: theme.textTheme.titleSmall),
            const SizedBox(height: UkweliSpacing.xs),
            Text(
              item.message ?? 'This request cannot be fact-checked.',
              style: theme.textTheme.bodyMedium,
            ),
          ],
        ),
      );
    }

    if (item.kind == FactCheckItemKind.error || item.result == null) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(UkweliSpacing.lg),
        decoration: BoxDecoration(
          color: palette.quickExitTint,
          borderRadius: BorderRadius.circular(UkweliSpacing.cardRadius),
          border: Border.all(color: palette.quickExit.withValues(alpha: 0.35)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _BadgePill(
              icon: Icons.error_outline_rounded,
              label: 'Verification Error',
              background: colors.surfaceContainerLowest,
              foreground: palette.quickExit,
            ),
            const SizedBox(height: UkweliSpacing.sm),
            Text(item.claim, style: theme.textTheme.titleSmall),
            const SizedBox(height: UkweliSpacing.xs),
            Text(
              item.message ?? 'Could not complete verification.',
              style: theme.textTheme.bodyMedium,
            ),
            if (item.resetAt != null) ...[
              const SizedBox(height: UkweliSpacing.xs),
              Text(
                'Quota resets at: ${item.resetAt!.toLocal()}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: palette.quickExit,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ],
        ),
      );
    }

    final result = item.result!;
    final verdictStyle = _verdictColors(result.verdict, palette, colors);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Tinted verdict banner strip at the top of the report card
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(
              horizontal: UkweliSpacing.lg,
              vertical: UkweliSpacing.md,
            ),
            decoration: BoxDecoration(
              color: verdictStyle.background,
              border: Border(
                bottom: BorderSide(
                  color: verdictStyle.foreground.withValues(alpha: 0.16),
                ),
              ),
            ),
            child: Wrap(
              spacing: UkweliSpacing.sm,
              runSpacing: UkweliSpacing.xs,
              crossAxisAlignment: WrapCrossAlignment.center,
              alignment: WrapAlignment.spaceBetween,
              children: [
                Wrap(
                  spacing: UkweliSpacing.xs,
                  runSpacing: UkweliSpacing.xs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _BadgePill(
                      icon: verdictStyle.icon,
                      label: result.verdict.label,
                      background: colors.surfaceContainerLowest,
                      foreground: verdictStyle.foreground,
                    ),
                    if (result.confidence.isNotEmpty)
                      _BadgePill(
                        label: '${_capitalize(result.confidence)} confidence',
                        background: colors.surfaceContainerLowest.withValues(
                          alpha: 0.75,
                        ),
                        foreground: colors.onSurfaceVariant,
                      ),
                  ],
                ),
                TtsListenButton(
                  itemId: item.id,
                  ttsService: viewModel.ttsService,
                  onPlay: () => viewModel.listenToResult(item.id, result),
                  compact: true,
                ),
              ],
            ),
          ),

          Padding(
            padding: const EdgeInsets.all(UkweliSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Claim quote block
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: UkweliSpacing.md,
                    vertical: UkweliSpacing.sm,
                  ),
                  decoration: BoxDecoration(
                    color: colors.surfaceContainer.withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.isFollowUp ? 'FOLLOW-UP QUESTION' : 'CHECKED CLAIM',
                        style: theme.textTheme.labelSmall,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        result.claim.isNotEmpty ? result.claim : item.claim,
                        style: theme.textTheme.titleSmall,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: UkweliSpacing.md),

                if (result.headline.isNotEmpty) ...[
                  Text(result.headline, style: theme.textTheme.titleLarge),
                  const SizedBox(height: UkweliSpacing.sm),
                ],
                if (result.explanation.isNotEmpty)
                  UkweliMarkdownText(
                    result.explanation,
                    baseStyle: theme.textTheme.bodyMedium,
                    onTapLink: onOpenSource,
                  ),

                if (result.evidence.isNotEmpty) ...[
                  const SizedBox(height: UkweliSpacing.lg),
                  Text('KEY EVIDENCE', style: theme.textTheme.labelSmall),
                  const SizedBox(height: UkweliSpacing.sm),
                  for (final ev in result.evidence) ...[
                    _EvidenceCard(
                      evidence: ev,
                      resolvedSource: _resolveEvidenceSource(
                        ev.source,
                        result.sources,
                      ),
                      onOpenSource: onOpenSource,
                      onAskMore: () => onQueryEvidence(result, ev),
                    ),
                    const SizedBox(height: UkweliSpacing.sm),
                  ],
                ],

                if (result.sources.isNotEmpty) ...[
                  const SizedBox(height: UkweliSpacing.md),
                  Text(
                    'SOURCES (${result.sources.length})',
                    style: theme.textTheme.labelSmall,
                  ),
                  const SizedBox(height: UkweliSpacing.xs),
                  for (final src in result.sources) ...[
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: InkWell(
                        onTap: () => onOpenSource(src.url),
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: colors.surfaceContainer,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.link_rounded,
                                size: 16,
                                color: colors.primary,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      src.title.isNotEmpty
                                          ? src.title
                                          : UkweliMarkdownText.compactUrlLabel(
                                              src.url,
                                            ),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style:
                                          theme.textTheme.bodySmall?.copyWith(
                                        color: colors.onSurface,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    Text(
                                      [
                                        if (src.source.isNotEmpty)
                                          src.source
                                        else if (src.url.isNotEmpty)
                                          UkweliMarkdownText.compactUrlLabel(
                                            src.url,
                                          ),
                                        if (src.credibilityTier.isNotEmpty)
                                          src.credibilityTier,
                                        if (src.age != null &&
                                            src.age!.isNotEmpty)
                                          src.age!,
                                      ].join(' • '),
                                      style: theme.textTheme.labelSmall,
                                    ),
                                  ],
                                ),
                              ),
                              Icon(
                                Icons.open_in_new_rounded,
                                size: 14,
                                color: colors.onSurfaceVariant,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ],

                const SizedBox(height: UkweliSpacing.md),
                Row(
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => onFollowUp(result),
                      icon: const Icon(Icons.reply_rounded, size: 16),
                      label: const Text('Ask a follow-up'),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(48, 38),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: UkweliSpacing.sm),
                Text(
                  'Research assistance only—always review the linked sources.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static ({Color background, Color foreground, IconData icon}) _verdictColors(
    FactCheckVerdict verdict,
    UkweliPalette palette,
    ColorScheme colors,
  ) {
    return switch (verdict) {
      FactCheckVerdict.trueVerdict => (
          background: palette.successTint,
          foreground: palette.success,
          icon: Icons.verified_rounded,
        ),
      FactCheckVerdict.falseVerdict => (
          background: palette.quickExitTint,
          foreground: palette.quickExit,
          icon: Icons.cancel_rounded,
        ),
      FactCheckVerdict.partiallyTrue => (
          background: palette.customaryTint,
          foreground: palette.customaryAccent,
          icon: Icons.rule_rounded,
        ),
      FactCheckVerdict.answer => (
          background: palette.lawTint,
          foreground: palette.lawAccent,
          icon: Icons.info_rounded,
        ),
      _ => (
          background: colors.surfaceContainer,
          foreground: colors.onSurfaceVariant,
          icon: Icons.help_outline_rounded,
        ),
    };
  }

  static String _capitalize(String s) =>
      s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';
}

class _EvidenceCard extends StatelessWidget {
  const _EvidenceCard({
    required this.evidence,
    required this.resolvedSource,
    required this.onOpenSource,
    required this.onAskMore,
  });

  final FactCheckEvidenceItem evidence;
  final ({String label, String? url}) resolvedSource;
  final ValueChanged<String> onOpenSource;
  final VoidCallback onAskMore;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final palette = context.palette;

    final accent = switch (evidence.stance) {
      FactCheckEvidenceStance.supports => palette.success,
      FactCheckEvidenceStance.contradicts => palette.quickExit,
      FactCheckEvidenceStance.context => palette.customaryAccent,
    };
    final tint = switch (evidence.stance) {
      FactCheckEvidenceStance.supports => palette.successTint,
      FactCheckEvidenceStance.contradicts => palette.quickExitTint,
      FactCheckEvidenceStance.context => palette.customaryTint,
    };
    final icon = switch (evidence.stance) {
      FactCheckEvidenceStance.supports => Icons.check_circle_outline_rounded,
      FactCheckEvidenceStance.contradicts => Icons.cancel_outlined,
      FactCheckEvidenceStance.context => Icons.info_outline_rounded,
    };

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(UkweliSpacing.md),
      decoration: BoxDecoration(
        color: colors.surfaceContainer.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(12),
        border: Border(
          left: BorderSide(color: accent, width: 3.5),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _BadgePill(
            icon: icon,
            label: evidence.stance.label,
            background: tint,
            foreground: accent,
          ),
          const SizedBox(height: UkweliSpacing.xs),
          UkweliMarkdownText(
            evidence.point,
            baseStyle: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurface,
              height: 1.48,
            ),
            onTapLink: onOpenSource,
          ),
          const SizedBox(height: UkweliSpacing.sm),
          Wrap(
            spacing: UkweliSpacing.xs,
            runSpacing: UkweliSpacing.xs,
            children: [
              if (resolvedSource.url != null)
                InkWell(
                  onTap: () => onOpenSource(resolvedSource.url!),
                  borderRadius: BorderRadius.circular(999),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: colors.surfaceContainerLowest,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: colors.primary.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.link_rounded,
                          size: 13,
                          color: colors.primary,
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            resolvedSource.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colors.primary,
                              letterSpacing: 0.1,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          Icons.open_in_new_rounded,
                          size: 12,
                          color: colors.primary,
                        ),
                      ],
                    ),
                  ),
                )
              else if (resolvedSource.label.isNotEmpty)
                _BadgePill(
                  icon: Icons.article_outlined,
                  label: resolvedSource.label,
                  background: colors.surfaceContainerLowest,
                  foreground: colors.onSurfaceVariant,
                ),
              InkWell(
                onTap: onAskMore,
                borderRadius: BorderRadius.circular(999),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: colors.surfaceContainerLowest,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: colors.outlineVariant),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.manage_search_rounded,
                        size: 13,
                        color: colors.onSurfaceVariant,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'More info',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colors.onSurface,
                          letterSpacing: 0.1,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BadgePill extends StatelessWidget {
  const _BadgePill({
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
