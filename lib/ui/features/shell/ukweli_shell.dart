import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../data/repositories/preferences_repository.dart';
import '../../../../data/services/tiny_voca_tts_service.dart';
import '../../core/theme/ukweli_theme.dart';
import '../../core/widgets/quick_exit_button.dart';
import '../../core/widgets/spotlight_tour_overlay.dart';
import '../ask/view_models/ask_view_model.dart';
import '../ask/views/ask_screen.dart';
import '../community/views/account_preview_sheet.dart';
import '../community/views/community_screen.dart';
import '../fact_check/view_models/fact_check_view_model.dart';
import '../fact_check/views/fact_check_screen.dart';
import '../library/view_models/library_view_model.dart';
import '../library/views/library_screen.dart';
import '../settings/view_models/offline_hub_view_model.dart';
import '../settings/views/offline_hub_screen.dart';
import '../support/view_models/support_view_model.dart';
import '../support/views/support_screen.dart';

/// Root navigation shell for Ukweli with persistent Quick Exit, periodic
/// knowledge-update notice, and interactive spotlight feature tour.
class UkweliShell extends StatefulWidget {
  const UkweliShell({
    super.key,
    required this.askViewModel,
    required this.supportViewModel,
    required this.factCheckViewModel,
    required this.libraryViewModel,
    required this.offlineHubViewModel,
    required this.ttsService,
    required this.preferencesRepository,
    required this.showTourInitially,
    required this.onTourCompleted,
  });

  final AskViewModel askViewModel;
  final SupportViewModel supportViewModel;
  final FactCheckViewModel factCheckViewModel;
  final LibraryViewModel libraryViewModel;
  final OfflineHubViewModel offlineHubViewModel;
  final TinyVocaTtsService ttsService;
  final PreferencesRepository preferencesRepository;
  final bool showTourInitially;
  final VoidCallback onTourCompleted;

  @override
  State<UkweliShell> createState() => _UkweliShellState();
}

class _UkweliShellState extends State<UkweliShell> with WidgetsBindingObserver {
  int _selectedIndex = 0;
  late bool _showSpotlightTour;
  int _tourStartStep = 0;

  final GlobalKey _quickExitKey = GlobalKey();
  final GlobalKey _accountButtonKey = GlobalKey();
  final GlobalKey _voiceCardKey = GlobalKey();
  final GlobalKey _factCheckFabKey = GlobalKey();
  final GlobalKey _pillarsKey = GlobalKey();
  final GlobalKey _composerKey = GlobalKey();
  final GlobalKey _supportEmergencyKey = GlobalKey();
  final GlobalKey _supportFilterKey = GlobalKey();
  final GlobalKey _libraryTabsKey = GlobalKey();
  final GlobalKey _libraryPillarKey = GlobalKey();
  final GlobalKey _communityHeaderKey = GlobalKey();
  final GlobalKey _communityComposerKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _showSpotlightTour = widget.showTourInitially;
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  List<SpotlightTourStep> get _tourSteps => [
        // Ask page spotlights (0..3)
        SpotlightTourStep(
          id: 'tour_voice_card',
          targetKey: _voiceCardKey,
          tabIndex: 0,
          icon: Icons.mic_none_rounded,
          title: 'Speak Privately Without Internet',
          description:
              'Tap here to speak your question aloud instead of typing. Ukweli can also read every answer back to you aloud.',
          spokenScript:
              'Tap this card to speak your question aloud instead of typing. Every answer can also be read aloud to you without internet.',
        ),
        SpotlightTourStep(
          id: 'tour_three_pillars',
          targetKey: _pillarsKey,
          tabIndex: 0,
          icon: Icons.balance_rounded,
          title: 'Three Equal Voices',
          description:
              'Every answer gives equal weight to Ugandan Law, Customary Reality in your community, and stories from women who have been there.',
          spokenScript:
              'Every answer holds three equal voices side by side: Ugandan law in plain language, how things work in our communities, and stories from women who have been there.',
        ),
        SpotlightTourStep(
          id: 'tour_composer',
          targetKey: _composerKey,
          tabIndex: 0,
          icon: Icons.forum_outlined,
          title: 'Ask Anything Privately',
          description:
              'Type or speak in plain words—about TFGBV, digital rights, abuse, land, or online threats. Everything stays privately on your phone.',
          spokenScript:
              'Type or speak your question right here in plain words. Everything stays privately on your phone.',
        ),
        SpotlightTourStep(
          id: 'tour_fact_check_addon',
          targetKey: _factCheckFabKey,
          tabIndex: 0,
          icon: Icons.fact_check_rounded,
          title: 'Fact-Check Viral Claims (Online)',
          description:
              'Ask is your private offline companion. Whenever you have internet, tap this floating Fact-Check button from any page to verify viral WhatsApp forwards, headlines, or rumours against trusted web sources in English, French, or Kiswahili—with verdicts and cited links.',
          spokenScript:
              'Ask is your private offline companion. Whenever you have internet, tap this floating Fact Check button from any page to verify viral WhatsApp forwards, headlines, or rumours against trusted web sources.',
        ),
        SpotlightTourStep(
          id: 'tour_quick_exit',
          targetKey: _quickExitKey,
          tabIndex: 0,
          icon: Icons.logout_rounded,
          title: 'Instant Quick Exit',
          description:
              'If someone walks near your phone, tap Quick Exit at any moment to immediately clear your conversation and stop any voice playing.',
          spokenScript:
              'For your safety on a shared phone, tap Quick Exit at the top right at any moment to clear your conversation and stop any voice playing.',
        ),
        // Support page spotlights (5..6)
        SpotlightTourStep(
          id: 'tour_support_emergency',
          targetKey: _supportEmergencyKey,
          tabIndex: 1,
          icon: Icons.call_rounded,
          title: 'Fast Free Help in an Emergency',
          description:
              'If you are in danger right now, tap once to call Sauti 116 (free, 24 hours) or Uganda Police 999—no mobile data needed.',
          spokenScript:
              'On the Support page, if you are in danger right now, tap once to call Sauti one one six for free twenty four hours a day, or Police nine nine nine.',
        ),
        SpotlightTourStep(
          id: 'tour_support_filters',
          targetKey: _supportFilterKey,
          tabIndex: 1,
          icon: Icons.support_rounded,
          title: 'Find Legal Aid, Shelters & Counsellors',
          description:
              'Search by district or pick what you need—like Legal Aid, Safe Shelter, or Probation Officers—to call, text, or copy verified numbers offline.',
          spokenScript:
              'Search by your district or choose a support category like legal aid, safe shelter, or probation officers to call or text trusted helpers even without mobile data.',
        ),
        // Library page spotlights (7..8)
        SpotlightTourStep(
          id: 'tour_library_tabs',
          targetKey: _libraryTabsKey,
          tabIndex: 2,
          icon: Icons.menu_book_rounded,
          title: 'Read Guides & Local Words',
          description:
              'Switch between plain-language Guides and Local Words—our shared dictionary connecting Luganda, Acholi, Runyankore, and English terms for rights and harm.',
          spokenScript:
              'In the Library, switch between plain language Guides and Local Words, which explains rights and safety terms in Luganda, Acholi, Runyankore, and English.',
        ),
        SpotlightTourStep(
          id: 'tour_library_pillars',
          targetKey: _libraryPillarKey,
          tabIndex: 2,
          icon: Icons.volume_up_rounded,
          title: 'Filter Voices & Listen Anytime',
          description:
              'Filter by Ugandan Law, Customary Reality, or Women\'s Stories, and tap Listen on any card to hear it read aloud offline.',
          spokenScript:
              'Filter library cards by Ugandan law, customary reality, or women\'s stories, and tap Listen on any card to hear it read aloud without internet.',
        ),
        // Community page spotlights (9..10)
        SpotlightTourStep(
          id: 'tour_community_header',
          targetKey: _communityHeaderKey,
          tabIndex: 3,
          icon: Icons.groups_rounded,
          title: 'Online Community Stories Circle',
          description:
              'Community is an online space (requires internet) where women across Uganda share what they are going through, stand with one another, and request confidential support.',
          spokenScript:
              'On the Community page, when you have internet, you can read stories shared by women across Uganda and stand with one another safely.',
        ),
        SpotlightTourStep(
          id: 'tour_community_account',
          targetKey: _accountButtonKey,
          tabIndex: 3,
          icon: Icons.account_circle_outlined,
          title: 'Create an Account or Sign In',
          description:
              'Tap the Account icon in the top bar anytime to create an anonymous community account or sign in—required before posting stories or requesting support.',
          spokenScript:
              'Tap the Account button at the top bar to create an anonymous community account or sign in whenever you want to post a story or request support.',
        ),
      ];

  void _startTourForCurrentTab() {
    final startStep = switch (_selectedIndex) {
      1 => 5, // Support spotlights
      2 => 7, // Library spotlights
      3 => 9, // Community spotlights
      _ => 0, // Full tour from Ask
    };
    setState(() {
      _tourStartStep = startStep;
      _showSpotlightTour = true;
    });
  }

  void _openFactCheckTool() {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (routeCtx) => Scaffold(
          appBar: AppBar(
            title: const Text('Fact-Check Tool'),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: UkweliSpacing.md),
                child: QuickExitButton(
                  onQuickExit: () async {
                    Navigator.of(routeCtx).pop();
                    await _handleQuickExit();
                  },
                ),
              ),
            ],
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(1),
              child: Divider(
                height: 1,
                color: Theme.of(routeCtx).colorScheme.outlineVariant,
              ),
            ),
          ),
          body: FactCheckScreen(viewModel: widget.factCheckViewModel),
        ),
      ),
    );
  }

  void _startFullTour() {
    setState(() {
      _selectedIndex = 0;
      _tourStartStep = 0;
      _showSpotlightTour = true;
    });
  }

  void _finishTour() {
    setState(() => _showSpotlightTour = false);
    widget.onTourCompleted();
  }

  Future<void> _handleQuickExit() async {
    await widget.askViewModel.quickExit();
    await widget.factCheckViewModel.clearSession();
    if (!mounted) return;
    setState(() => _selectedIndex = 0);
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        const SnackBar(
          content: Text('Session cleared. Nothing was saved to this phone.'),
          duration: Duration(seconds: 2),
        ),
      );
  }

  Future<void> _callNumber(String rawPhone) async {
    final sanitized = rawPhone.replaceAll(RegExp(r'[^0-9+]'), '');
    final uri = Uri(scheme: 'tel', path: sanitized);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Dial $rawPhone on your phone keypad.')),
      );
    }
  }

  Future<void> _smsNumber(String rawPhone) async {
    final sanitized = rawPhone.replaceAll(RegExp(r'[^0-9+]'), '');
    final uri = Uri(scheme: 'sms', path: sanitized);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Send an SMS to $rawPhone.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Stack(
      children: [
        Scaffold(
          appBar: AppBar(
            titleSpacing: UkweliSpacing.lg,
            title: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: colors.primary,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                const Flexible(
                  child: Text('Ukweli', overflow: TextOverflow.ellipsis),
                ),
              ],
            ),
            actions: [
              IconButton(
                key: _accountButtonKey,
                onPressed: () => AccountPreviewSheet.show(context),
                tooltip: 'Account — Sign in or create account',
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.account_circle_outlined, size: 22),
              ),
              IconButton(
                onPressed: _startTourForCurrentTab,
                tooltip: 'Show how this page works',
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.help_outline_rounded, size: 22),
              ),
              const SizedBox(width: 2),
              Padding(
                padding: const EdgeInsets.only(right: UkweliSpacing.md),
                child: QuickExitButton(
                  key: _quickExitKey,
                  onQuickExit: _handleQuickExit,
                ),
              ),
            ],
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(1),
              child: Divider(height: 1, color: colors.outlineVariant),
            ),
          ),
          body: Column(
            children: [
              ListenableBuilder(
                listenable: widget.offlineHubViewModel,
                builder: (context, _) {
                  final update = widget.offlineHubViewModel.availableUpdate;
                  if (update == null || _selectedIndex == 4) {
                    return const SizedBox.shrink();
                  }
                  return Material(
                    color: colors.primaryContainer,
                    child: InkWell(
                      onTap: () => setState(() => _selectedIndex = 4),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: UkweliSpacing.lg,
                          vertical: 10,
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.system_update_alt_rounded,
                              size: 18,
                              color: colors.onPrimaryContainer,
                            ),
                            const SizedBox(width: UkweliSpacing.sm),
                            Expanded(
                              child: Text(
                                'New community knowledge v${update.latestVersion} available (${update.humanSize})',
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: colors.onPrimaryContainer,
                                ),
                              ),
                            ),
                            Text(
                              'Review',
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: colors.primary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
              Expanded(
                child: _AnimatedTabStack(
                  index: _selectedIndex,
                  children: [
                    AskScreen(
                      viewModel: widget.askViewModel,
                      voiceCardKey: _voiceCardKey,
                      pillarsKey: _pillarsKey,
                      composerKey: _composerKey,
                      onOpenSupport: () => setState(() => _selectedIndex = 1),
                      onOpenOfflineHub: () => setState(() => _selectedIndex = 4),
                      onCallNumber: _callNumber,
                    ),
                    SupportScreen(
                      viewModel: widget.supportViewModel,
                      emergencyStripKey: _supportEmergencyKey,
                      filterKey: _supportFilterKey,
                      onCallNumber: _callNumber,
                      onSmsNumber: _smsNumber,
                    ),
                    LibraryScreen(
                      viewModel: widget.libraryViewModel,
                      tabsKey: _libraryTabsKey,
                      pillarFilterKey: _libraryPillarKey,
                    ),
                    CommunityScreen(
                      headerKey: _communityHeaderKey,
                      composerKey: _communityComposerKey,
                    ),
                    OfflineHubScreen(
                      viewModel: widget.offlineHubViewModel,
                      onOpenGettingStarted: _startFullTour,
                      onDeleteAllChats: widget.askViewModel.deleteAllChats,
                    ),
                  ],
                ),
              ),
            ],
          ),
          floatingActionButton: _selectedIndex == 4
              ? null
              : AnimatedPadding(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  // Lift cleanly above Ask's bottom text composer so the FAB
                  // never blocks the Send or Mic buttons.
                  padding: EdgeInsets.only(bottom: _selectedIndex == 0 ? 74 : 2),
                  child: FloatingActionButton.extended(
                    key: _factCheckFabKey,
                    heroTag: 'ukweli_fact_check_fab',
                    onPressed: _openFactCheckTool,
                    backgroundColor: context.palette.lawAccent,
                    foregroundColor: colors.onPrimary,
                    elevation: 4,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                    icon: const Icon(Icons.fact_check_rounded, size: 20),
                    label: const Text(
                      'Fact-Check',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.2,
                      ),
                    ),
                  ),
                ),
          bottomNavigationBar: Container(
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: colors.outlineVariant)),
            ),
            child: NavigationBar(
              selectedIndex: _selectedIndex,
              onDestinationSelected: (index) =>
                  setState(() => _selectedIndex = index),
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.forum_outlined),
                  selectedIcon: Icon(Icons.forum_rounded),
                  label: 'Ask',
                ),
                NavigationDestination(
                  icon: Icon(Icons.support_outlined),
                  selectedIcon: Icon(Icons.support_rounded),
                  label: 'Support',
                ),
                NavigationDestination(
                  icon: Icon(Icons.menu_book_outlined),
                  selectedIcon: Icon(Icons.menu_book_rounded),
                  label: 'Library',
                ),
                NavigationDestination(
                  icon: Icon(Icons.groups_outlined),
                  selectedIcon: Icon(Icons.groups_rounded),
                  label: 'Community',
                ),
                NavigationDestination(
                  icon: Icon(Icons.settings_outlined),
                  selectedIcon: Icon(Icons.settings_rounded),
                  label: 'Settings',
                ),
              ],
            ),
          ),
        ),
        if (_showSpotlightTour)
          SpotlightTourOverlay(
            key: ValueKey('tour_$_tourStartStep'),
            steps: _tourSteps,
            initialStepIndex: _tourStartStep,
            onSelectTab: (idx) {
              if (_selectedIndex != idx) {
                setState(() => _selectedIndex = idx);
              }
            },
            onFinish: _finishTour,
            ttsService: widget.ttsService,
            preferencesRepository: widget.preferencesRepository,
          ),
      ],
    );
  }
}

/// Smoothly transitions between tabs with an opaque surface background and
/// `Offstage` inactive pages so previous pages NEVER bleed through behind the
/// active screen while preserving each tab's scroll position and state.
class _AnimatedTabStack extends StatelessWidget {
  const _AnimatedTabStack({
    required this.index,
    required this.children,
  });

  final int index;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final surface = Theme.of(context).colorScheme.surface;
    return Stack(
      fit: StackFit.expand,
      children: [
        for (var i = 0; i < children.length; i++)
          Offstage(
            offstage: i != index,
            child: TickerMode(
              enabled: i == index,
              child: ColoredBox(
                color: surface,
                child: i == index
                    ? TweenAnimationBuilder<double>(
                        key: ValueKey('tab_transition_$index'),
                        tween: Tween<double>(begin: 0.0, end: 1.0),
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeOutCubic,
                        builder: (context, t, child) {
                          return Opacity(
                            opacity: 0.6 + (0.4 * t),
                            child: Transform.translate(
                              offset: Offset(0, (1.0 - t) * 10),
                              child: child,
                            ),
                          );
                        },
                        child: children[i],
                      )
                    : children[i],
              ),
            ),
          ),
      ],
    );
  }
}
