import 'package:material_ui/material_ui.dart';

import '../../../../domain/models/knowledge_chunk.dart';
import '../../../../domain/models/lexicon_entry.dart';
import '../../../core/theme/ukweli_theme.dart';
import '../../../core/widgets/pillar_badge.dart';
import '../../../core/widgets/tts_listen_button.dart';
import '../view_models/library_view_model.dart';

/// Browse all three equal knowledge pillars (Ugandan Law, Customary Reality,
/// Women's Stories) plus Pollicy's multilingual Community Lexicon offline.
class LibraryScreen extends StatelessWidget {
  const LibraryScreen({
    super.key,
    required this.viewModel,
    this.tabsKey,
    this.pillarFilterKey,
  });

  final LibraryViewModel viewModel;
  final GlobalKey? tabsKey;
  final GlobalKey? pillarFilterKey;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return DefaultTabController(
      length: 2,
      child: ListenableBuilder(
        listenable: viewModel,
        builder: (context, _) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  UkweliSpacing.lg,
                  UkweliSpacing.lg,
                  UkweliSpacing.lg,
                  UkweliSpacing.sm,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Community Knowledge',
                      style: theme.textTheme.headlineMedium,
                    ),
                    const SizedBox(height: UkweliSpacing.xs),
                    Text(
                      'Read or listen offline. Ugandan law, customary practice, and women\'s own stories stand side by side.',
                      style: theme.textTheme.bodySmall,
                    ),
                    const SizedBox(height: UkweliSpacing.md),
                    TextField(
                      onChanged: viewModel.updateSearch,
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.search_rounded),
                        hintText: 'Search law, stories, or Luganda/Acholi terms…',
                        isDense: true,
                      ),
                    ),
                  ],
                ),
              ),
              TabBar(
                key: tabsKey,
                labelColor: colors.primary,
                unselectedLabelColor: colors.onSurfaceVariant,
                indicatorColor: colors.primary,
                dividerColor: colors.outlineVariant,
                tabs: [
                  Tab(text: 'Guides (${viewModel.chunks.length})'),
                  Tab(text: 'Local Words (${viewModel.lexicon.length})'),
                ],
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    _KnowledgeTab(
                      viewModel: viewModel,
                      pillarFilterKey: pillarFilterKey,
                    ),
                    _LexiconTab(viewModel: viewModel),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _KnowledgeTab extends StatelessWidget {
  const _KnowledgeTab({required this.viewModel, this.pillarFilterKey});

  final LibraryViewModel viewModel;
  final GlobalKey? pillarFilterKey;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        UkweliSpacing.lg,
        UkweliSpacing.md,
        UkweliSpacing.lg,
        UkweliSpacing.xxl,
      ),
      children: [
        // Warm editorial woven baskets & community knowledge illustration
        Container(
          width: double.infinity,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(UkweliSpacing.cardRadius),
            border: Border.all(
              color: Theme.of(context).colorScheme.outlineVariant,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: AspectRatio(
            aspectRatio: 16 / 9,
            child: Image.asset(
              'assets/images/library_header.jpg',
              fit: BoxFit.cover,
              semanticLabel:
                  'Ugandan woven baskets, open plain-language books, and soundwaves symbolizing shared women\'s knowledge.',
            ),
          ),
        ),
        const SizedBox(height: UkweliSpacing.md),
        SingleChildScrollView(
          key: pillarFilterKey,
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              Padding(
                padding: const EdgeInsets.only(right: UkweliSpacing.sm),
                child: ChoiceChip(
                  label: const Text('All voices'),
                  selected: viewModel.selectedPillar == null,
                  onSelected: (_) => viewModel.selectPillar(null),
                ),
              ),
              for (final pillar in KnowledgePillar.values)
                Padding(
                  padding: const EdgeInsets.only(right: UkweliSpacing.sm),
                  child: ChoiceChip(
                    label: Text(pillar.shortLabel),
                    selected: viewModel.selectedPillar == pillar,
                    onSelected: (_) => viewModel.selectPillar(pillar),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: UkweliSpacing.md),
        if (viewModel.isLoading)
          const Padding(
            padding: EdgeInsets.all(UkweliSpacing.xl),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (viewModel.chunks.isEmpty)
          Padding(
            padding: const EdgeInsets.all(UkweliSpacing.xl),
            child: Text(
              'No entries match your search yet.',
              style: theme.textTheme.bodyMedium,
            ),
          )
        else
          for (final chunk in viewModel.chunks) ...[
            PillarSectionCard(
              pillar: chunk.pillar,
              heading: chunk.title,
              body: chunk.body,
              trailing: TtsListenButton(
                itemId: chunk.id,
                ttsService: viewModel.ttsService,
                onPlay: () => viewModel.listenToChunk(chunk),
                compact: true,
              ),
              footer: Text(
                '${chunk.region} • ${chunk.sourceAttribution}',
                style: theme.textTheme.bodySmall,
              ),
            ),
            const SizedBox(height: UkweliSpacing.md),
          ],
      ],
    );
  }
}

class _LexiconTab extends StatelessWidget {
  const _LexiconTab({required this.viewModel});

  final LibraryViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(
        UkweliSpacing.lg,
        UkweliSpacing.md,
        UkweliSpacing.lg,
        UkweliSpacing.xxl,
      ),
      itemCount: viewModel.lexicon.length + 1,
      separatorBuilder: (_, _) => const SizedBox(height: UkweliSpacing.md),
      itemBuilder: (context, index) {
        if (index == 0) {
          return Container(
            width: double.infinity,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(UkweliSpacing.cardRadius),
              border: Border.all(color: colors.outlineVariant),
            ),
            clipBehavior: Clip.antiAlias,
            child: AspectRatio(
              aspectRatio: 16 / 9,
              child: Image.asset(
                'assets/images/lexicon_header.jpg',
                fit: BoxFit.cover,
                semanticLabel:
                    'An elder and a younger Ugandan woman sharing wisdom beneath an acacia branch.',
              ),
            ),
          );
        }
        final LexiconEntry entry = viewModel.lexicon[index - 1];
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(UkweliSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        entry.term,
                        style: theme.textTheme.titleLarge,
                      ),
                    ),
                    TtsListenButton(
                      itemId: entry.id,
                      ttsService: viewModel.ttsService,
                      onPlay: () => viewModel.listenToLexicon(entry),
                      compact: true,
                    ),
                  ],
                ),
                const SizedBox(height: UkweliSpacing.sm),
                Text(entry.livedMeaning, style: theme.textTheme.bodyMedium),
                if (entry.localTerms.isNotEmpty) ...[
                  const SizedBox(height: UkweliSpacing.md),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(UkweliSpacing.md),
                    decoration: BoxDecoration(
                      color: colors.surfaceContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final kv in entry.localTerms.entries)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 2),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                SizedBox(
                                  width: 92,
                                  child: Text(
                                    _langLabel(kv.key),
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: colors.primary,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: Text(
                                    kv.value,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: colors.onSurface,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ],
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
      },
    );
  }

  String _langLabel(String code) {
    return switch (code) {
      'lg' => 'LUGANDA',
      'ach' => 'ACHOLI',
      'nyn' => 'RUNYANKORE',
      _ => code.toUpperCase(),
    };
  }
}
