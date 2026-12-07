import 'package:material_ui/material_ui.dart';

import '../../../../data/repositories/preferences_repository.dart';
import '../../../../data/services/gemma_llm_service.dart';
import '../../../core/theme/ukweli_theme.dart';

/// Mandatory first-run Gemma 3 offline model setup screen.
///
/// Requires downloading Gemma 3 onto the device once (with a clear Wi-Fi
/// recommendation caveat) before entering Ukweli, so every conversation runs
/// 100% offline with zero cloud servers.
class GemmaSetupScreen extends StatefulWidget {
  const GemmaSetupScreen({
    super.key,
    required this.gemmaService,
    required this.preferencesRepository,
    required this.onReadyToEnterApp,
    required this.onBack,
  });

  final GemmaLlmService gemmaService;
  final PreferencesRepository preferencesRepository;
  final VoidCallback onReadyToEnterApp;
  final VoidCallback onBack;

  @override
  State<GemmaSetupScreen> createState() => _GemmaSetupScreenState();
}

class _GemmaSetupScreenState extends State<GemmaSetupScreen> {
  GemmaModelOption _selectedOption = GemmaLlmService.supportedModels.first;

  Future<void> _startDownload() async {
    await widget.preferencesRepository
        .setSelectedGemmaModelId(_selectedOption.id);
    await widget.gemmaService.downloadModel(_selectedOption);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final palette = context.palette;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          onPressed: widget.onBack,
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        title: const Text('Offline Setup'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: colors.outlineVariant),
        ),
      ),
      body: SafeArea(
        child: ValueListenableBuilder<GemmaState>(
          valueListenable: widget.gemmaService.state,
          builder: (context, gemma, _) {
            final isDownloading = gemma.status == GemmaModelStatus.downloading;
            final isReady = gemma.isReady;
            final isUnsupported =
                gemma.status == GemmaModelStatus.unsupportedPlatform;

            return Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.all(UkweliSpacing.xl),
                    children: [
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
                          aspectRatio: 16 / 9,
                          child: Image.asset(
                            'assets/images/setup_header.jpg',
                            fit: BoxFit.cover,
                            semanticLabel:
                                'A hand holding a phone on woven East African cloth beside a warm glowing terracotta lantern.',
                          ),
                        ),
                      ),
                      const SizedBox(height: UkweliSpacing.lg),
                      Text(
                        'ONE-TIME PREPARATION',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colors.primary,
                          letterSpacing: 0.9,
                        ),
                      ),
                      const SizedBox(height: UkweliSpacing.xs),
                      Text(
                        'Save Ukweli\'s offline helper on your phone',
                        style: theme.textTheme.headlineMedium,
                      ),
                      const SizedBox(height: UkweliSpacing.sm),
                      Text(
                        'Ukweli keeps everything private on your phone—no outside servers ever see what you ask. Download Ukweli\'s helper once now so you can get answers anywhere without internet.',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: UkweliSpacing.lg),

                      // Wi-Fi Recommended Caveat Box
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(UkweliSpacing.lg),
                        decoration: BoxDecoration(
                          color: palette.customaryTint,
                          borderRadius: BorderRadius.circular(
                            UkweliSpacing.cardRadius,
                          ),
                          border: Border.all(
                            color: palette.customaryAccent.withValues(
                              alpha: 0.35,
                            ),
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: palette.customaryAccent.withValues(
                                  alpha: 0.14,
                                ),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(
                                Icons.wifi_rounded,
                                color: palette.customaryAccent,
                                size: 22,
                              ),
                            ),
                            const SizedBox(width: UkweliSpacing.md),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Wi-Fi strongly recommended',
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      color: palette.customaryAccent,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'This one-time download is about 557 MB for the Standard Helper (or 2.4 GB for newer phones). Connect to Wi-Fi or a community hotspot to save your mobile data. After this, Ukweli uses zero data.',
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: colors.onSurface,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: UkweliSpacing.xl),

                      // Helper size selection
                      Text(
                        'CHOOSE WHAT FITS YOUR PHONE',
                        style: theme.textTheme.labelSmall,
                      ),
                      const SizedBox(height: UkweliSpacing.sm),
                      for (final option in GemmaLlmService.supportedModels) ...[
                        _ModelChoiceTile(
                          option: option,
                          selected: _selectedOption.id == option.id,
                          enabled: !isDownloading && !isReady,
                          onTap: () =>
                              setState(() => _selectedOption = option),
                        ),
                        const SizedBox(height: UkweliSpacing.sm),
                      ],

                      // Live download progress or status banner
                      if (isDownloading) ...[
                        const SizedBox(height: UkweliSpacing.md),
                        Container(
                          padding: const EdgeInsets.all(UkweliSpacing.lg),
                          decoration: BoxDecoration(
                            color: colors.surfaceContainerLowest,
                            borderRadius: BorderRadius.circular(
                              UkweliSpacing.cardRadius,
                            ),
                            border: Border.all(color: colors.outlineVariant),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      gemma.statusMessage,
                                      style: theme.textTheme.titleSmall,
                                    ),
                                  ),
                                  Text(
                                    '${gemma.downloadPercent}%',
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      color: colors.primary,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: UkweliSpacing.sm),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(6),
                                child: LinearProgressIndicator(
                                  minHeight: 8,
                                  value: gemma.downloadPercent / 100.0,
                                ),
                              ),
                              const SizedBox(height: UkweliSpacing.sm),
                              Text(
                                'Keep Ukweli open until the download finishes.',
                                style: theme.textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ] else if (isReady) ...[
                        const SizedBox(height: UkweliSpacing.md),
                        Container(
                          padding: const EdgeInsets.all(UkweliSpacing.lg),
                          decoration: BoxDecoration(
                            color: palette.successTint,
                            borderRadius: BorderRadius.circular(
                              UkweliSpacing.cardRadius,
                            ),
                            border: Border.all(
                              color: palette.success.withValues(alpha: 0.3),
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.check_circle_rounded,
                                color: palette.success,
                                size: 24,
                              ),
                              const SizedBox(width: UkweliSpacing.md),
                              Expanded(
                                child: Text(
                                  'All set! Ukweli is saved on your phone and ready to work completely offline.',
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: palette.success,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ] else if (gemma.status == GemmaModelStatus.error ||
                          isUnsupported) ...[
                        const SizedBox(height: UkweliSpacing.md),
                        Container(
                          padding: const EdgeInsets.all(UkweliSpacing.lg),
                          decoration: BoxDecoration(
                            color: colors.errorContainer,
                            borderRadius: BorderRadius.circular(
                              UkweliSpacing.cardRadius,
                            ),
                          ),
                          child: Text(
                            gemma.statusMessage,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.onErrorContainer,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                // Pinned bottom action area
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(
                    UkweliSpacing.xl,
                    UkweliSpacing.md,
                    UkweliSpacing.xl,
                    UkweliSpacing.lg,
                  ),
                  decoration: BoxDecoration(
                    color: colors.surfaceContainerLowest,
                    border: Border(
                      top: BorderSide(color: colors.outlineVariant),
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: double.infinity,
                        child: isReady
                            ? FilledButton.icon(
                                onPressed: widget.onReadyToEnterApp,
                                icon: const Icon(
                                  Icons.arrow_forward_rounded,
                                  size: 18,
                                ),
                                iconAlignment: IconAlignment.end,
                                label: const Text('Start Using Ukweli'),
                              )
                            : FilledButton.icon(
                                onPressed: isDownloading || isUnsupported
                                    ? null
                                    : _startDownload,
                                icon: const Icon(
                                  Icons.download_rounded,
                                  size: 18,
                                ),
                                label: Text(
                                  isDownloading
                                      ? 'Downloading (${gemma.downloadPercent}%)…'
                                      : 'Download ${_selectedOption.approxSizeLabel} Now',
                                ),
                              ),
                      ),
                      if (!isReady) ...[
                        const SizedBox(height: 8),
                        Text(
                          'Needed once before first use • Reading answers aloud is already built in.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _ModelChoiceTile extends StatelessWidget {
  const _ModelChoiceTile({
    required this.option,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final GemmaModelOption option;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return InkWell(
      onTap: enabled ? onTap : null,
      borderRadius: BorderRadius.circular(UkweliSpacing.cardRadius),
      child: Container(
        padding: const EdgeInsets.all(UkweliSpacing.lg),
        decoration: BoxDecoration(
          color: selected
              ? colors.primaryContainer.withValues(alpha: 0.55)
              : colors.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(UkweliSpacing.cardRadius),
          border: Border.all(
            color: selected ? colors.primary : colors.outlineVariant,
            width: selected ? 1.6 : 1,
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              selected
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_off_rounded,
              color: selected ? colors.primary : colors.onSurfaceVariant,
              size: 22,
            ),
            const SizedBox(width: UkweliSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          option.name,
                          style: theme.textTheme.titleMedium,
                        ),
                      ),
                      Text(
                        option.approxSizeLabel,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: colors.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(option.subtitle, style: theme.textTheme.bodySmall),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
