import 'package:material_ui/material_ui.dart';

import '../../../../data/services/gemma_llm_service.dart';
import '../../../../data/services/offline_stt_service.dart';
import '../../../core/theme/ukweli_theme.dart';
import '../../../core/widgets/tts_listen_button.dart';
import '../view_models/offline_hub_view_model.dart';

/// Transparent on-device hub for:
/// 1. Public GitHub Knowledge Base Sync (periodic online checks -> local SQLite)
/// 2. Bundled `tiny-voca` English TTS Voice Controls & Offline Test
/// 3. Offline Gemma 3 LiteRT-LM Model Manager (1B & 270M)
/// 4. Offline English Speech-to-Text (`sherpa_onnx` Whisper Tiny)
class OfflineHubScreen extends StatefulWidget {
  const OfflineHubScreen({
    super.key,
    required this.viewModel,
    required this.onOpenGettingStarted,
    required this.onDeleteAllChats,
  });

  final OfflineHubViewModel viewModel;
  final VoidCallback onOpenGettingStarted;
  final Future<void> Function() onDeleteAllChats;

  @override
  State<OfflineHubScreen> createState() => _OfflineHubScreenState();
}

class _OfflineHubScreenState extends State<OfflineHubScreen> {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final vm = widget.viewModel;

        return ListView(
          padding: const EdgeInsets.fromLTRB(
            UkweliSpacing.lg,
            UkweliSpacing.lg,
            UkweliSpacing.lg,
            UkweliSpacing.xxl,
          ),
          children: [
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
                  'assets/images/setup_header.jpg',
                  fit: BoxFit.cover,
                  semanticLabel:
                      'A hand holding a phone on woven East African cloth beside a warm glowing terracotta lantern.',
                ),
              ),
            ),
            const SizedBox(height: UkweliSpacing.lg),
            Text(
              'Settings & Updates',
              style: theme.textTheme.headlineMedium,
            ),
            const SizedBox(height: UkweliSpacing.xs),
            Text(
              'Everything stays private on your phone. Manage your reading voice, offline helper, and community updates here.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: UkweliSpacing.xl),

            // 1. Community Knowledge Updates
            const _SectionHeader(
              eyebrow: 'COMMUNITY UPDATES',
              title: 'Keep Laws, Stories & Support Fresh',
            ),
            const SizedBox(height: UkweliSpacing.sm),
            _KnowledgeSyncCard(viewModel: vm),
            const SizedBox(height: UkweliSpacing.xl),

            // 2. Built-in Reading Voice
            const _SectionHeader(
              eyebrow: 'READING VOICE',
              title: 'How Ukweli Reads Answers Aloud',
            ),
            const SizedBox(height: UkweliSpacing.sm),
            _TinyVocaCard(viewModel: vm),
            const SizedBox(height: UkweliSpacing.xl),

            // 3. Offline Helper
            const _SectionHeader(
              eyebrow: 'OFFLINE HELPER',
              title: 'Saved Helper on Your Phone',
            ),
            const SizedBox(height: UkweliSpacing.sm),
            _GemmaCard(viewModel: vm),
            const SizedBox(height: UkweliSpacing.xl),

            // 4. Voice Typing (Speak Questions)
            const _SectionHeader(
              eyebrow: 'VOICE TYPING',
              title: 'Speak Your Questions Offline',
            ),
            const SizedBox(height: UkweliSpacing.sm),
            _OfflineSttCard(viewModel: vm),
            const SizedBox(height: UkweliSpacing.xl),

            // 5. Replay Guided Highlight Tour
            Card(
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: UkweliSpacing.lg,
                  vertical: UkweliSpacing.sm,
                ),
                leading: Icon(
                  Icons.help_outline_rounded,
                  color: colors.primary,
                ),
                title: Text(
                  'Replay Guided Tour',
                  style: theme.textTheme.titleMedium,
                ),
                subtitle: Text(
                  'Highlight Ask, Fact-Check, Support, Library, and Community again.',
                  style: theme.textTheme.bodySmall,
                ),
                trailing: const Icon(Icons.arrow_forward_rounded, size: 18),
                onTap: widget.onOpenGettingStarted,
              ),
            ),
            const SizedBox(height: UkweliSpacing.md),

            // 6. Delete All Saved Chats
            Card(
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: UkweliSpacing.lg,
                  vertical: UkweliSpacing.sm,
                ),
                leading: Icon(
                  Icons.delete_sweep_outlined,
                  color: context.palette.quickExit,
                ),
                title: Text(
                  'Delete All Saved Chats',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: context.palette.quickExit,
                  ),
                ),
                subtitle: Text(
                  'Permanently remove every saved conversation from this phone.',
                  style: theme.textTheme.bodySmall,
                ),
                onTap: () async {
                  final confirmed = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('Delete all saved chats?'),
                      content: const Text(
                        'This removes every saved conversation from your phone permanently.',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.of(ctx).pop(false),
                          child: const Text('Cancel'),
                        ),
                        FilledButton(
                          onPressed: () => Navigator.of(ctx).pop(true),
                          child: const Text('Delete all'),
                        ),
                      ],
                    ),
                  );
                  if (confirmed == true) {
                    await widget.onDeleteAllChats();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('All saved chats deleted.'),
                        ),
                      );
                    }
                  }
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.eyebrow, required this.title});

  final String eyebrow;
  final String title;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(eyebrow, style: theme.textTheme.labelSmall),
        const SizedBox(height: 2),
        Text(title, style: theme.textTheme.titleLarge),
      ],
    );
  }
}

class _KnowledgeSyncCard extends StatelessWidget {
  const _KnowledgeSyncCard({required this.viewModel});

  final OfflineHubViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final stats = viewModel.kbStats;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(UkweliSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (stats != null) ...[
              Wrap(
                spacing: UkweliSpacing.sm,
                runSpacing: UkweliSpacing.sm,
                children: [
                  _StatPill(label: 'Edition ${stats.packVersion}'),
                  _StatPill(label: '${stats.lawCount} Law guides'),
                  _StatPill(label: '${stats.customaryCount} Community guides'),
                  _StatPill(label: '${stats.storyCount} Stories'),
                  _StatPill(label: '${stats.lexiconCount} Local words'),
                  _StatPill(label: '${stats.referralCount} Support contacts'),
                ],
              ),
              const SizedBox(height: UkweliSpacing.md),
            ],
            Text(
              'Check occasionally when you have Wi-Fi or data to bring in newly added laws, women\'s stories, and updated support numbers.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: UkweliSpacing.md),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: viewModel.isCheckingUpdate
                    ? null
                    : () => viewModel.checkForUpdates(),
                icon: viewModel.isCheckingUpdate
                    ? SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: colors.onPrimary,
                        ),
                      )
                    : const Icon(Icons.sync_rounded, size: 18),
                label: Text(
                  viewModel.isCheckingUpdate
                      ? 'Checking…'
                      : 'Check for Updates',
                ),
              ),
            ),
            if (viewModel.syncMessage != null) ...[
              const SizedBox(height: UkweliSpacing.md),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(UkweliSpacing.md),
                decoration: BoxDecoration(
                  color: viewModel.syncIsError
                      ? colors.errorContainer
                      : context.palette.successTint,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  viewModel.syncMessage!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: viewModel.syncIsError
                        ? colors.onErrorContainer
                        : context.palette.success,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
            if (viewModel.availableUpdate != null) ...[
              const SizedBox(height: UkweliSpacing.md),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(UkweliSpacing.md),
                decoration: BoxDecoration(
                  color: colors.primaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Update v${viewModel.availableUpdate!.latestVersion} available (${viewModel.availableUpdate!.humanSize})',
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: colors.onPrimaryContainer,
                      ),
                    ),
                    if (viewModel.availableUpdate!.releaseNotes.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        viewModel.availableUpdate!.releaseNotes,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onPrimaryContainer,
                        ),
                      ),
                    ],
                    const SizedBox(height: UkweliSpacing.sm),
                    FilledButton(
                      onPressed: viewModel.isApplyingUpdate
                          ? null
                          : viewModel.applyAvailableUpdate,
                      child: Text(
                        viewModel.isApplyingUpdate
                            ? 'Updating local database…'
                            : 'Download & Apply Update',
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _TinyVocaCard extends StatelessWidget {
  const _TinyVocaCard({required this.viewModel});

  final OfflineHubViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(UkweliSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: palette.successTint,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'Built in • Ready Offline',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: palette.success,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: UkweliSpacing.sm),
            Text(
              'Choose the voice and speed you find most comfortable when listening to answers offline.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: UkweliSpacing.md),
            Wrap(
              spacing: UkweliSpacing.sm,
              runSpacing: UkweliSpacing.xs,
              children: [
                ChoiceChip(
                  label: const Text("Woman's voice"),
                  selected: viewModel.ttsVoice == 'F2',
                  onSelected: (_) => viewModel.setTtsVoice('F2'),
                ),
                ChoiceChip(
                  label: const Text("Man's voice"),
                  selected: viewModel.ttsVoice == 'M2',
                  onSelected: (_) => viewModel.setTtsVoice('M2'),
                ),
              ],
            ),
            const SizedBox(height: UkweliSpacing.md),
            Row(
              children: [
                Text('Speaking pace', style: theme.textTheme.labelMedium),
                Expanded(
                  child: Slider(
                    value: viewModel.ttsSpeed,
                    min: 0.80,
                    max: 1.20,
                    divisions: 8,
                    label: '${viewModel.ttsSpeed.toStringAsFixed(2)}×',
                    onChanged: viewModel.setTtsSpeed,
                  ),
                ),
              ],
            ),
            const SizedBox(height: UkweliSpacing.sm),
            TtsListenButton(
              itemId: 'tiny_voca_voice_test',
              ttsService: viewModel.ttsService,
              onPlay: viewModel.testTinyVocaVoice,
              label: 'Play sample voice',
            ),
          ],
        ),
      ),
    );
  }
}

class _GemmaCard extends StatelessWidget {
  const _GemmaCard({required this.viewModel});

  final OfflineHubViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return ValueListenableBuilder<GemmaState>(
      valueListenable: viewModel.gemmaService.state,
      builder: (context, gemma, _) {
        final isDownloading = gemma.status == GemmaModelStatus.downloading;
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(UkweliSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(gemma.statusMessage, style: theme.textTheme.bodyMedium),
                if (isDownloading) ...[
                  const SizedBox(height: UkweliSpacing.md),
                  LinearProgressIndicator(
                    value: gemma.downloadPercent / 100.0,
                  ),
                ],
                const SizedBox(height: UkweliSpacing.md),
                for (final option in GemmaLlmService.supportedModels) ...[
                  Container(
                    margin: const EdgeInsets.only(bottom: UkweliSpacing.sm),
                    padding: const EdgeInsets.all(UkweliSpacing.md),
                    decoration: BoxDecoration(
                      color: colors.surfaceContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                option.name,
                                style: theme.textTheme.titleSmall,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${option.approxSizeLabel} • ${option.ramRequirement}',
                                style: theme.textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        FilledButton.tonal(
                          onPressed: isDownloading ||
                                  gemma.status ==
                                      GemmaModelStatus.unsupportedPlatform
                              ? null
                              : () => viewModel.downloadGemma(option),
                          child: Text(
                            gemma.isReady && gemma.selectedModelId == option.id
                                ? 'Saved'
                                : 'Download',
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (gemma.isReady)
                  TextButton.icon(
                    onPressed: viewModel.removeGemma,
                    icon: const Icon(Icons.delete_outline_rounded, size: 18),
                    label: const Text('Free up phone storage'),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _OfflineSttCard extends StatelessWidget {
  const _OfflineSttCard({required this.viewModel});

  final OfflineHubViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ValueListenableBuilder<SttState>(
      valueListenable: viewModel.sttService.state,
      builder: (context, stt, _) {
        final downloading = stt.modelStatus == SttModelStatus.downloading;
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(UkweliSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(stt.statusMessage, style: theme.textTheme.bodyMedium),
                if (stt.errorMessage != null) ...[
                  const SizedBox(height: UkweliSpacing.sm),
                  Text(
                    stt.errorMessage!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.error,
                    ),
                  ),
                ],
                if (downloading) ...[
                  const SizedBox(height: UkweliSpacing.md),
                  LinearProgressIndicator(value: stt.downloadPercent / 100.0),
                ],
                const SizedBox(height: UkweliSpacing.md),
                Row(
                  children: [
                    if (!stt.isReady)
                      FilledButton.icon(
                        onPressed: downloading
                            ? null
                            : viewModel.downloadOfflineStt,
                        icon: const Icon(Icons.download_rounded, size: 18),
                        label: const Text('Turn On Voice Typing (~113 MB)'),
                      )
                    else
                      OutlinedButton.icon(
                        onPressed: viewModel.removeOfflineStt,
                        icon: const Icon(Icons.delete_outline_rounded, size: 18),
                        label: const Text('Remove Voice Typing'),
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _StatPill extends StatelessWidget {
  const _StatPill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: colors.surfaceContainer,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Text(label, style: theme.textTheme.labelSmall),
    );
  }
}
