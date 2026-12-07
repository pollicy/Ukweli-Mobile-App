import 'package:material_ui/material_ui.dart';

import '../../../../data/services/offline_stt_service.dart';
import '../../../../domain/models/app_language.dart';
import '../../../../domain/models/chat_session.dart';
import '../../../../domain/models/grounded_answer.dart';
import '../../../../domain/models/knowledge_chunk.dart';
import '../../../../domain/models/referral_service.dart';
import '../../../core/theme/ukweli_theme.dart';
import '../../../core/widgets/pillar_badge.dart';
import '../../../core/widgets/tts_listen_button.dart';
import '../../../core/widgets/ukweli_markdown_text.dart';
import '../view_models/ask_view_model.dart';

class AskScreen extends StatefulWidget {
  const AskScreen({
    super.key,
    required this.viewModel,
    required this.onOpenSupport,
    required this.onOpenOfflineHub,
    required this.onCallNumber,
    this.voiceCardKey,
    this.pillarsKey,
    this.composerKey,
  });

  final AskViewModel viewModel;
  final VoidCallback onOpenSupport;
  final VoidCallback onOpenOfflineHub;
  final Future<void> Function(String phone) onCallNumber;
  final GlobalKey? voiceCardKey;
  final GlobalKey? pillarsKey;
  final GlobalKey? composerKey;

  @override
  State<AskScreen> createState() => _AskScreenState();
}

class _AskScreenState extends State<AskScreen> {
  final TextEditingController _inputController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _inputController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _submitText() {
    final text = _inputController.text.trim();
    if (text.isEmpty) return;
    _inputController.clear();
    widget.viewModel.askQuestion(text);
    _scrollToBottomSoon();
  }

  void _scrollToBottomSoon() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent + 240,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    });
  }

  Future<void> _confirmDeleteSession(
    BuildContext context,
    AskViewModel vm,
    ChatSession session,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this chat?'),
        content: Text(
          'This removes "${session.title}" permanently from your phone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await vm.deleteSession(session.id);
    }
  }

  Future<void> _showHistorySheet(BuildContext context, AskViewModel vm) async {
    await vm.refreshSessions();
    if (!context.mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerLowest,
      builder: (sheetCtx) {
        return ListenableBuilder(
          listenable: vm,
          builder: (context, _) {
            final theme = Theme.of(context);
            final colors = theme.colorScheme;
            final sessions = vm.sessions;

            return SafeArea(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.75,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        UkweliSpacing.lg,
                        0,
                        UkweliSpacing.lg,
                        UkweliSpacing.md,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Past Chats',
                                  style: theme.textTheme.headlineSmall,
                                ),
                                Text(
                                  'Saved only on this phone. Delete anytime.',
                                  style: theme.textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          FilledButton.tonalIcon(
                            onPressed: () {
                              Navigator.of(sheetCtx).pop();
                              vm.startNewChat();
                            },
                            icon: const Icon(Icons.add_rounded, size: 18),
                            label: const Text('New chat'),
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(48, 40),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Divider(height: 1, color: colors.outlineVariant),
                    if (sessions.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(UkweliSpacing.xl),
                        child: Text(
                          'No saved chats yet. Your conversations will appear here privately on your phone.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      )
                    else
                      Flexible(
                        child: ListView.separated(
                          shrinkWrap: true,
                          padding: const EdgeInsets.all(UkweliSpacing.md),
                          itemCount: sessions.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: UkweliSpacing.sm),
                          itemBuilder: (context, idx) {
                            final s = sessions[idx];
                            final isSelected = vm.activeSession?.id == s.id;
                            return Material(
                              color: isSelected
                                  ? colors.primaryContainer.withValues(
                                      alpha: 0.55,
                                    )
                                  : colors.surface,
                              borderRadius: BorderRadius.circular(14),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(14),
                                onTap: () async {
                                  Navigator.of(sheetCtx).pop();
                                  await vm.openSession(s);
                                  _scrollToBottomSoon();
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: UkweliSpacing.md,
                                    vertical: UkweliSpacing.md,
                                  ),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: isSelected
                                          ? colors.primary
                                          : colors.outlineVariant,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              s.title,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: theme.textTheme.titleSmall,
                                            ),
                                            const SizedBox(height: 3),
                                            Text(
                                              '${s.turnCount} ${s.turnCount == 1 ? 'message' : 'messages'} • ${_formatSessionDate(s.updatedAt)}',
                                              style: theme.textTheme.bodySmall,
                                            ),
                                          ],
                                        ),
                                      ),
                                      IconButton(
                                        onPressed: () =>
                                            vm.deleteSession(s.id),
                                        tooltip: 'Delete chat',
                                        icon: Icon(
                                          Icons.delete_outline_rounded,
                                          color: context.palette.quickExit,
                                          size: 20,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    if (sessions.isNotEmpty) ...[
                      Divider(height: 1, color: colors.outlineVariant),
                      Padding(
                        padding: const EdgeInsets.all(UkweliSpacing.md),
                        child: SizedBox(
                          width: double.infinity,
                          child: TextButton.icon(
                            onPressed: () async {
                              final confirmAll = await showDialog<bool>(
                                context: sheetCtx,
                                builder: (ctx) => AlertDialog(
                                  title: const Text('Delete all chats?'),
                                  content: const Text(
                                    'This removes every saved conversation from your phone permanently.',
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () =>
                                          Navigator.of(ctx).pop(false),
                                      child: const Text('Cancel'),
                                    ),
                                    FilledButton(
                                      onPressed: () =>
                                          Navigator.of(ctx).pop(true),
                                      child: const Text('Delete all'),
                                    ),
                                  ],
                                ),
                              );
                              if (confirmAll == true) {
                                await vm.deleteAllChats();
                                if (sheetCtx.mounted) {
                                  Navigator.of(sheetCtx).pop();
                                }
                              }
                            },
                            icon: Icon(
                              Icons.delete_sweep_outlined,
                              color: context.palette.quickExit,
                            ),
                            label: Text(
                              'Delete all chats',
                              style: TextStyle(
                                color: context.palette.quickExit,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  String _formatSessionDate(DateTime dt) {
    final now = DateTime.now();
    final diff = now.difference(dt);
    if (diff.inMinutes < 2) return 'Just now';
    if (diff.inHours < 24 && now.day == dt.day) {
      final hh = dt.hour.toString().padLeft(2, '0');
      final mm = dt.minute.toString().padLeft(2, '0');
      return 'Today, $hh:$mm';
    }
    if (diff.inHours < 48) return 'Yesterday';
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return '${dt.day} ${months[dt.month - 1]}';
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final vm = widget.viewModel;
        final hasConversation = vm.answers.isNotEmpty || vm.isThinking;

        return Column(
          children: [
            _LanguageStrip(
              selected: vm.selectedLanguage,
              onSelect: vm.selectLanguage,
              savedChatCount: vm.sessions.length,
              hasActiveChat: hasConversation,
              onOpenHistory: () => _showHistorySheet(context, vm),
              onNewChat: vm.startNewChat,
              onDeleteActiveChat: vm.activeSession == null
                  ? null
                  : () => _confirmDeleteSession(context, vm, vm.activeSession!),
            ),
            if (vm.bannerNotice != null)
              _InlineNoticeBanner(
                message: vm.bannerNotice!,
                onDismiss: vm.clearNotice,
              ),
            Expanded(
              child: hasConversation
                  ? _ConversationFeed(
                      controller: _scrollController,
                      answers: vm.answers,
                      isThinking: vm.isThinking,
                      pendingQuestion: vm.pendingQuestion,
                      streamingPreview: vm.streamingPreview,
                      viewModel: vm,
                      onOpenSupport: widget.onOpenSupport,
                      onCallNumber: widget.onCallNumber,
                    )
                  : _CalmVoiceFirstLanding(
                      voiceCardKey: widget.voiceCardKey,
                      pillarsKey: widget.pillarsKey,
                      onTapStarter: (q) {
                        vm.askQuestion(q);
                        _scrollToBottomSoon();
                      },
                      onTapSpeak: () => vm.toggleVoiceInput(
                        onNeedSttDownload: widget.onOpenOfflineHub,
                      ),
                      sttService: vm.sttService,
                    ),
            ),
            _ComposerBar(
              key: widget.composerKey,
              controller: _inputController,
              isThinking: vm.isThinking,
              sttService: vm.sttService,
              onSend: _submitText,
              onTapMic: () => vm.toggleVoiceInput(
                onNeedSttDownload: widget.onOpenOfflineHub,
              ),
            ),
          ],
        );
      },
    );
  }
}

class _LanguageStrip extends StatelessWidget {
  const _LanguageStrip({
    required this.selected,
    required this.onSelect,
    required this.savedChatCount,
    required this.hasActiveChat,
    required this.onOpenHistory,
    required this.onNewChat,
    required this.onDeleteActiveChat,
  });

  final AppLanguage selected;
  final ValueChanged<AppLanguage> onSelect;
  final int savedChatCount;
  final bool hasActiveChat;
  final VoidCallback onOpenHistory;
  final VoidCallback onNewChat;
  final VoidCallback? onDeleteActiveChat;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(
        UkweliSpacing.lg,
        UkweliSpacing.sm,
        UkweliSpacing.lg,
        UkweliSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(bottom: BorderSide(color: colors.outlineVariant)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.shield_outlined,
                size: 14,
                color: colors.secondary,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Private offline chat • Delete anytime',
                  maxLines: 1,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colors.secondary,
                    fontWeight: FontWeight.w600,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 6),
              InkWell(
                onTap: onOpenHistory,
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: colors.surfaceContainer,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: colors.outlineVariant),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.history_rounded,
                        size: 14,
                        color: colors.onSurface,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        savedChatCount > 0 ? 'Chats ($savedChatCount)' : 'Chats',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colors.onSurface,
                          letterSpacing: 0.1,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (hasActiveChat) ...[
                const SizedBox(width: 6),
                InkWell(
                  onTap: onNewChat,
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: colors.primaryContainer,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.add_comment_outlined,
                      size: 15,
                      color: colors.primary,
                    ),
                  ),
                ),
                if (onDeleteActiveChat != null) ...[
                  const SizedBox(width: 4),
                  InkWell(
                    onTap: onDeleteActiveChat,
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: context.palette.quickExitTint,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        Icons.delete_outline_rounded,
                        size: 15,
                        color: context.palette.quickExit,
                      ),
                    ),
                  ),
                ],
              ],
            ],
          ),
          const SizedBox(height: 6),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final lang in AppLanguage.values) ...[
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(
                        lang.isVoiceActive
                            ? lang.englishName
                            : '${lang.englishName} · Words',
                      ),
                      selected: selected == lang,
                      onSelected: (_) => onSelect(lang),
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _InlineNoticeBanner extends StatelessWidget {
  const _InlineNoticeBanner({
    required this.message,
    required this.onDismiss,
  });

  final String message;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: UkweliSpacing.lg,
        vertical: UkweliSpacing.md,
      ),
      color: colors.tertiaryContainer,
      child: Row(
        children: [
          Icon(
            Icons.info_outline_rounded,
            size: 18,
            color: colors.onTertiaryContainer,
          ),
          const SizedBox(width: UkweliSpacing.sm),
          Expanded(
            child: Text(
              message,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onTertiaryContainer,
              ),
            ),
          ),
          IconButton(
            onPressed: onDismiss,
            icon: Icon(
              Icons.close_rounded,
              size: 18,
              color: colors.onTertiaryContainer,
            ),
            tooltip: 'Dismiss notice',
          ),
        ],
      ),
    );
  }
}

class _CalmVoiceFirstLanding extends StatelessWidget {
  const _CalmVoiceFirstLanding({
    required this.onTapStarter,
    required this.onTapSpeak,
    required this.sttService,
    this.voiceCardKey,
    this.pillarsKey,
  });

  final ValueChanged<String> onTapStarter;
  final VoidCallback onTapSpeak;
  final SpeechToTextService sttService;
  final GlobalKey? voiceCardKey;
  final GlobalKey? pillarsKey;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        UkweliSpacing.lg,
        UkweliSpacing.md,
        UkweliSpacing.lg,
        UkweliSpacing.xl,
      ),
      children: [
        // Warm editorial voice-first illustration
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
              'assets/images/ask_header.jpg',
              fit: BoxFit.cover,
              semanticLabel:
                  'A calm Ugandan woman speaking gently with botanical leaves and soft soundwaves.',
            ),
          ),
        ),
        const SizedBox(height: UkweliSpacing.lg),
        Text(
          'What is weighing on you today?',
          style: theme.textTheme.headlineMedium,
        ),
        const SizedBox(height: UkweliSpacing.xs),
        Text(
          'Speak or write in plain words. Everything stays on this phone and clears when you tap Quick Exit.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: UkweliSpacing.lg),

        // Voice-first action card
        ValueListenableBuilder<SttState>(
          valueListenable: sttService.state,
          builder: (context, stt, _) {
            final recording = stt.isRecording;
            final transcribing = stt.isTranscribing;
            return InkWell(
              key: voiceCardKey,
              onTap: onTapSpeak,
              borderRadius: BorderRadius.circular(UkweliSpacing.cardRadius),
              child: Container(
                padding: const EdgeInsets.all(UkweliSpacing.lg),
                decoration: BoxDecoration(
                  color: recording
                      ? colors.primaryContainer
                      : colors.surfaceContainerLowest,
                  borderRadius: BorderRadius.circular(UkweliSpacing.cardRadius),
                  border: Border.all(
                    color: recording ? colors.primary : colors.outlineVariant,
                    width: recording ? 1.5 : 1,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: recording
                            ? colors.primary
                            : colors.primaryContainer,
                        shape: BoxShape.circle,
                      ),
                      child: transcribing
                          ? Padding(
                              padding: const EdgeInsets.all(14),
                              child: CircularProgressIndicator(
                                strokeWidth: 2.2,
                                color: colors.primary,
                              ),
                            )
                          : Icon(
                              recording
                                  ? Icons.stop_rounded
                                  : Icons.mic_none_rounded,
                              color: recording
                                  ? colors.onPrimary
                                  : colors.primary,
                              size: 26,
                            ),
                    ),
                    const SizedBox(width: UkweliSpacing.lg),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            recording
                                ? 'Listening… tap to finish'
                                : transcribing
                                    ? 'Understanding your voice…'
                                    : stt.isReady
                                        ? 'Tap to speak your question'
                                        : 'Set up voice typing (speak questions)',
                            style: theme.textTheme.titleMedium,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            stt.isReady
                                ? 'Speak privately offline and listen to spoken replies'
                                : 'Listening to answers works now • Turn on voice typing in Settings to speak',
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
        const SizedBox(height: UkweliSpacing.xl),

        // Three-pillar explanation row
        Column(
          key: pillarsKey,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'EVERY ANSWER HOLDS THREE EQUAL VOICES',
              style: theme.textTheme.labelSmall,
            ),
            const SizedBox(height: UkweliSpacing.sm),
            const Wrap(
              spacing: UkweliSpacing.sm,
              runSpacing: UkweliSpacing.sm,
              children: [
                PillarBadge(pillar: KnowledgePillar.statutoryLaw),
                PillarBadge(pillar: KnowledgePillar.customaryPractice),
                PillarBadge(pillar: KnowledgePillar.womensStory),
              ],
            ),
          ],
        ),
        const SizedBox(height: UkweliSpacing.xl),

        Text(
          'QUESTIONS WOMEN OFTEN ASK',
          style: theme.textTheme.labelSmall,
        ),
        const SizedBox(height: UkweliSpacing.md),
        for (final prompt in AskViewModel.starterQuestions) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: UkweliSpacing.sm),
            child: InkWell(
              onTap: () => onTapStarter(prompt),
              borderRadius: BorderRadius.circular(UkweliSpacing.cardRadius),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: UkweliSpacing.lg,
                  vertical: 14,
                ),
                decoration: BoxDecoration(
                  color: colors.surfaceContainerLowest,
                  borderRadius: BorderRadius.circular(UkweliSpacing.cardRadius),
                  border: Border.all(color: colors.outlineVariant),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        prompt,
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                    const SizedBox(width: UkweliSpacing.sm),
                    Icon(
                      Icons.arrow_forward_rounded,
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
    );
  }
}

class _ConversationFeed extends StatelessWidget {
  const _ConversationFeed({
    required this.controller,
    required this.answers,
    required this.isThinking,
    required this.pendingQuestion,
    required this.streamingPreview,
    required this.viewModel,
    required this.onOpenSupport,
    required this.onCallNumber,
  });

  final ScrollController controller;
  final List<GroundedAnswer> answers;
  final bool isThinking;
  final String? pendingQuestion;
  final String streamingPreview;
  final AskViewModel viewModel;
  final VoidCallback onOpenSupport;
  final Future<void> Function(String phone) onCallNumber;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return ListView(
      controller: controller,
      padding: const EdgeInsets.fromLTRB(
        UkweliSpacing.lg,
        UkweliSpacing.lg,
        UkweliSpacing.lg,
        UkweliSpacing.xl,
      ),
      children: [
        for (final answer in answers) ...[
          _UserQuestionCard(question: answer.question),
          const SizedBox(height: UkweliSpacing.md),
          if (answer.isConversational)
            _ConversationalReplyCard(
              answer: answer,
              viewModel: viewModel,
            )
          else
            _GroundedAnswerThread(
              answer: answer,
              viewModel: viewModel,
              onOpenSupport: onOpenSupport,
              onCallNumber: onCallNumber,
            ),
          const SizedBox(height: UkweliSpacing.xl),
        ],
        if (isThinking && pendingQuestion != null) ...[
          _UserQuestionCard(question: pendingQuestion!),
          const SizedBox(height: UkweliSpacing.md),
          Container(
            padding: const EdgeInsets.all(UkweliSpacing.lg),
            decoration: BoxDecoration(
              color: colors.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(UkweliSpacing.cardRadius),
              border: Border.all(
                color: streamingPreview.isNotEmpty
                    ? colors.primary.withValues(alpha: 0.4)
                    : colors.outlineVariant,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    SizedBox(
                      width: 15,
                      height: 15,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: colors.primary,
                      ),
                    ),
                    const SizedBox(width: UkweliSpacing.sm),
                    Text(
                      streamingPreview.isNotEmpty
                          ? 'Ukweli is writing…'
                          : 'Thinking privately on your phone…',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colors.primary,
                      ),
                    ),
                  ],
                ),
                if (streamingPreview.isNotEmpty) ...[
                  const SizedBox(height: UkweliSpacing.md),
                  UkweliMarkdownText(
                    streamingPreview,
                    baseStyle: theme.textTheme.bodyLarge,
                    showStreamingCursor: true,
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _ConversationalReplyCard extends StatelessWidget {
  const _ConversationalReplyCard({
    required this.answer,
    required this.viewModel,
  });

  final GroundedAnswer answer;
  final AskViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Container(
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
            runSpacing: UkweliSpacing.sm,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                answer.engineSource.badgeLabel,
                style: theme.textTheme.labelSmall,
              ),
              TtsListenButton(
                itemId: answer.id,
                ttsService: viewModel.ttsService,
                onPlay: () => viewModel.listenToAnswer(answer),
                label: 'Listen',
                compact: true,
              ),
            ],
          ),
          const SizedBox(height: UkweliSpacing.md),
          UkweliMarkdownText(
            answer.conversationalBody,
            baseStyle: theme.textTheme.bodyLarge,
          ),
        ],
      ),
    );
  }
}

class _UserQuestionCard extends StatelessWidget {
  const _UserQuestionCard({required this.question});

  final String question;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Align(
      alignment: Alignment.centerRight,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 320),
        padding: const EdgeInsets.symmetric(
          horizontal: UkweliSpacing.lg,
          vertical: UkweliSpacing.md,
        ),
        decoration: BoxDecoration(
          color: colors.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(UkweliSpacing.cardRadius),
          border: Border.all(color: colors.outlineVariant),
        ),
        child: Text(
          question,
          style: theme.textTheme.bodyLarge?.copyWith(
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

class _GroundedAnswerThread extends StatelessWidget {
  const _GroundedAnswerThread({
    required this.answer,
    required this.viewModel,
    required this.onOpenSupport,
    required this.onCallNumber,
  });

  final GroundedAnswer answer;
  final AskViewModel viewModel;
  final VoidCallback onOpenSupport;
  final Future<void> Function(String phone) onCallNumber;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final bodyText = answer.conversationalBody.trim().isNotEmpty
        ? answer.conversationalBody.trim()
        : [
            answer.empathyOpening,
            answer.lawSummary,
            answer.customarySummary,
          ].where((s) => s.trim().isNotEmpty).join('\n\n');

    // Collect distinct matched community notes (at most 1 per pillar) as
    // optional tap-to-read references instead of forcing 3 giant boxes every turn.
    final Map<KnowledgePillar, KnowledgeChunk> sourceByPillar = {};
    for (final chunk in answer.citedChunks) {
      sourceByPillar.putIfAbsent(chunk.pillar, () => chunk);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Natural, adaptive Ukweli response bubble
        Container(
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
                runSpacing: UkweliSpacing.sm,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    answer.engineSource.badgeLabel,
                    style: theme.textTheme.labelSmall,
                  ),
                  TtsListenButton(
                    itemId: answer.id,
                    ttsService: viewModel.ttsService,
                    onPlay: () => viewModel.listenToAnswer(answer),
                    label: 'Listen',
                    compact: true,
                  ),
                ],
              ),
              const SizedBox(height: UkweliSpacing.md),
              UkweliMarkdownText(
                bodyText,
                baseStyle: theme.textTheme.bodyLarge,
              ),
            ],
          ),
        ),

        // Optional tap-to-read context notes & local words (never overwhelming)
        if (sourceByPillar.isNotEmpty || answer.matchedLexicon.isNotEmpty) ...[
          const SizedBox(height: UkweliSpacing.sm),
          Text(
            'READ MORE FROM COMMUNITY NOTES',
            style: theme.textTheme.labelSmall,
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: UkweliSpacing.sm,
            runSpacing: UkweliSpacing.sm,
            children: [
              for (final entry in sourceByPillar.entries)
                _SourcePillButton(
                  chunk: entry.value,
                  onTap: () => _openChunkSheet(context, entry.value),
                ),
              for (final lex in answer.matchedLexicon.take(2))
                ActionChip(
                  avatar: Icon(
                    Icons.translate_rounded,
                    size: 15,
                    color: colors.primary,
                  ),
                  label: Text(lex.term),
                  onPressed: () {
                    showModalBottomSheet<void>(
                      context: context,
                      showDragHandle: true,
                      backgroundColor: colors.surfaceContainerLowest,
                      builder: (ctx) => Padding(
                        padding: const EdgeInsets.fromLTRB(
                          UkweliSpacing.xl,
                          UkweliSpacing.sm,
                          UkweliSpacing.xl,
                          UkweliSpacing.xxl,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(lex.term, style: theme.textTheme.headlineSmall),
                            const SizedBox(height: UkweliSpacing.sm),
                            Text(
                              lex.livedMeaning,
                              style: theme.textTheme.bodyMedium,
                            ),
                            const SizedBox(height: UkweliSpacing.lg),
                            for (final entry in lex.localTerms.entries)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: Text(
                                  '${_langName(entry.key)}: ${entry.value}',
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    color: colors.primary,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
            ],
          ),
        ],

        if (answer.suggestedReferrals.isNotEmpty) ...[
          const SizedBox(height: UkweliSpacing.md),
          _InlineReferralStrip(
            referrals: answer.suggestedReferrals,
            onCallNumber: onCallNumber,
            onViewAll: onOpenSupport,
          ),
        ],
      ],
    );
  }

  void _openChunkSheet(BuildContext context, KnowledgeChunk chunk) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: colors.surfaceContainerLowest,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            UkweliSpacing.xl,
            UkweliSpacing.sm,
            UkweliSpacing.xl,
            UkweliSpacing.xxl,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(child: PillarBadge(pillar: chunk.pillar)),
                  const SizedBox(width: UkweliSpacing.sm),
                  TtsListenButton(
                    itemId: 'sheet_${chunk.id}',
                    ttsService: viewModel.ttsService,
                    onPlay: () async {
                      await viewModel.ttsService.speak(
                        itemId: 'sheet_${chunk.id}',
                        text: '${chunk.title}. ${chunk.body}',
                      );
                    },
                    label: 'Listen',
                    compact: true,
                  ),
                ],
              ),
              const SizedBox(height: UkweliSpacing.md),
              Text(chunk.title, style: theme.textTheme.headlineSmall),
              const SizedBox(height: UkweliSpacing.sm),
              Text(chunk.body, style: theme.textTheme.bodyLarge),
              const SizedBox(height: UkweliSpacing.md),
              Text(
                '${chunk.region} • ${chunk.sourceAttribution}',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _langName(String code) {
    return switch (code) {
      'lg' => 'Luganda',
      'ach' => 'Acholi',
      'nyn' => 'Runyankore',
      _ => code.toUpperCase(),
    };
  }
}

class _SourcePillButton extends StatelessWidget {
  const _SourcePillButton({required this.chunk, required this.onTap});

  final KnowledgeChunk chunk;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final visuals = pillarVisuals(context, chunk.pillar);
    final theme = Theme.of(context);
    return Material(
      color: visuals.tint,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: visuals.accent.withValues(alpha: 0.25)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(visuals.icon, size: 14, color: visuals.accent),
              const SizedBox(width: 6),
              Text(
                chunk.pillar.shortLabel,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: visuals.accent,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InlineReferralStrip extends StatelessWidget {
  const _InlineReferralStrip({
    required this.referrals,
    required this.onCallNumber,
    required this.onViewAll,
  });

  final List<ReferralService> referrals;
  final Future<void> Function(String phone) onCallNumber;
  final VoidCallback onViewAll;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(UkweliSpacing.lg),
      decoration: BoxDecoration(
        color: colors.secondaryContainer.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(UkweliSpacing.cardRadius),
        border: Border.all(color: colors.secondary.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'TRUSTED PEOPLE WHO CAN HELP',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colors.onSecondaryContainer,
                  ),
                ),
              ),
              TextButton(
                onPressed: onViewAll,
                child: const Text('All contacts'),
              ),
            ],
          ),
          const SizedBox(height: UkweliSpacing.sm),
          for (final ref in referrals) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: UkweliSpacing.sm),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(ref.name, style: theme.textTheme.titleSmall),
                        Text(
                          '${ref.district} • ${ref.phone}',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: () => onCallNumber(ref.phone),
                    icon: const Icon(Icons.call_rounded, size: 16),
                    label: const Text('Call'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(48, 40),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ComposerBar extends StatelessWidget {
  const _ComposerBar({
    super.key,
    required this.controller,
    required this.isThinking,
    required this.sttService,
    required this.onSend,
    required this.onTapMic,
  });

  final TextEditingController controller;
  final bool isThinking;
  final SpeechToTextService sttService;
  final VoidCallback onSend;
  final VoidCallback onTapMic;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(
          UkweliSpacing.md,
          UkweliSpacing.sm,
          UkweliSpacing.md,
          UkweliSpacing.md,
        ),
        decoration: BoxDecoration(
          color: colors.surfaceContainerLowest,
          border: Border(top: BorderSide(color: colors.outlineVariant)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            ValueListenableBuilder<SttState>(
              valueListenable: sttService.state,
              builder: (context, stt, _) {
                final recording = stt.isRecording;
                return IconButton.filledTonal(
                  onPressed: isThinking ? null : onTapMic,
                  tooltip: recording ? 'Stop listening' : 'Speak offline',
                  style: IconButton.styleFrom(
                    minimumSize: const Size(48, 48),
                    backgroundColor: recording
                        ? colors.primary
                        : colors.surfaceContainer,
                    foregroundColor: recording
                        ? colors.onPrimary
                        : colors.onSurface,
                  ),
                  icon: Icon(
                    recording ? Icons.stop_rounded : Icons.mic_none_rounded,
                  ),
                );
              },
            ),
            const SizedBox(width: UkweliSpacing.sm),
            Expanded(
              child: TextField(
                controller: controller,
                minLines: 1,
                maxLines: 3,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => onSend(),
                decoration: const InputDecoration(
                  hintText: 'Ask Ukweli privately…',
                  isDense: true,
                ),
              ),
            ),
            const SizedBox(width: UkweliSpacing.sm),
            IconButton.filled(
              onPressed: isThinking ? null : onSend,
              tooltip: 'Send question',
              style: IconButton.styleFrom(
                minimumSize: const Size(48, 48),
                backgroundColor: colors.primary,
                foregroundColor: colors.onPrimary,
              ),
              icon: const Icon(Icons.arrow_upward_rounded),
            ),
          ],
        ),
      ),
    );
  }
}
