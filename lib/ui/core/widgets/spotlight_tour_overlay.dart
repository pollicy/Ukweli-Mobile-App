import 'package:material_ui/material_ui.dart';

import '../../../data/repositories/preferences_repository.dart';
import '../../../data/services/tiny_voca_tts_service.dart';
import '../theme/ukweli_theme.dart';
import 'tts_listen_button.dart';

/// Describes a single live UI section highlighted during Ukweli's interactive
/// spotlight tour.
class SpotlightTourStep {
  const SpotlightTourStep({
    required this.id,
    required this.targetKey,
    required this.tabIndex,
    required this.title,
    required this.description,
    required this.spokenScript,
    required this.icon,
  });

  final String id;
  final GlobalKey targetKey;
  final int tabIndex;
  final String title;
  final String description;
  final String spokenScript;
  final IconData icon;
}

/// Interactive spotlight coach-mark overlay that dims the live screen, cuts a
/// crisp rounded window around the target widget, and displays an editorial
/// explanation dialog pointing right at that feature.
class SpotlightTourOverlay extends StatefulWidget {
  const SpotlightTourOverlay({
    super.key,
    required this.steps,
    required this.onSelectTab,
    required this.onFinish,
    required this.ttsService,
    required this.preferencesRepository,
    this.initialStepIndex = 0,
  });

  final List<SpotlightTourStep> steps;
  final ValueChanged<int> onSelectTab;
  final VoidCallback onFinish;
  final TinyVocaTtsService ttsService;
  final PreferencesRepository preferencesRepository;
  final int initialStepIndex;

  @override
  State<SpotlightTourOverlay> createState() => _SpotlightTourOverlayState();
}

class _SpotlightTourOverlayState extends State<SpotlightTourOverlay> {
  late int _index;
  Rect? _targetRect;

  @override
  void initState() {
    super.initState();
    _index = widget.initialStepIndex.clamp(0, widget.steps.length - 1);
    _activateStep(_index);
  }

  @override
  void dispose() {
    widget.ttsService.stop();
    super.dispose();
  }

  void _activateStep(int newIndex) {
    widget.ttsService.stop();
    final step = widget.steps[newIndex];
    widget.onSelectTab(step.tabIndex);
    setState(() {
      _index = newIndex;
      _targetRect = null;
    });
    // Wait two frames so tab transition & layout settle, scroll the target
    // cleanly into view if it lives in a scrollable list, then measure it.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted || _index != newIndex) return;
        final ctx = step.targetKey.currentContext;
        if (ctx != null && Scrollable.maybeOf(ctx) != null) {
          try {
            await Scrollable.ensureVisible(
              ctx,
              alignment: 0.18,
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
            );
          } catch (_) {}
        }
        if (!mounted || _index != newIndex) return;
        _measureTarget();
      });
    });
  }

  void _measureTarget() {
    final step = widget.steps[_index];
    final ctx = step.targetKey.currentContext;
    if (ctx == null) {
      setState(() => _targetRect = null);
      return;
    }
    final box = ctx.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) {
      setState(() => _targetRect = null);
      return;
    }

    final screenSize = MediaQuery.of(context).size;
    final topLeft = box.localToGlobal(Offset.zero);
    final inflated = (topLeft & box.size).inflate(6);
    final clamped = Rect.fromLTRB(
      inflated.left.clamp(4.0, screenSize.width - 4.0),
      inflated.top.clamp(4.0, screenSize.height - 4.0),
      inflated.right.clamp(4.0, screenSize.width - 4.0),
      inflated.bottom.clamp(4.0, screenSize.height - 4.0),
    );
    setState(() {
      _targetRect = clamped;
    });
  }

  Future<void> _listenCurrentStep() async {
    final step = widget.steps[_index];
    final voice = await widget.preferencesRepository.getTtsVoice();
    final speed = await widget.preferencesRepository.getTtsSpeed();
    await widget.ttsService.speak(
      itemId: step.id,
      text: step.spokenScript,
      voiceId: voice,
      speed: speed,
    );
  }

  void _next() {
    if (_index < widget.steps.length - 1) {
      _activateStep(_index + 1);
    } else {
      widget.ttsService.stop();
      widget.onSelectTab(0);
      widget.onFinish();
    }
  }

  void _previous() {
    if (_index > 0) {
      _activateStep(_index - 1);
    }
  }

  void _skip() {
    widget.ttsService.stop();
    widget.onSelectTab(0);
    widget.onFinish();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final media = MediaQuery.of(context);
    final screenSize = media.size;
    final step = widget.steps[_index];
    final isLast = _index == widget.steps.length - 1;

    final rect = _targetRect;
    final safeTop = media.padding.top + 12;
    final safeBottom = media.padding.bottom + 12;
    const gap = 14.0;

    // Anchor the callout strictly on whichever side of the cutout has more
    // room (using exact `bottom` when above, `top` when below) so the dialog
    // NEVER obscures the spotlighted target regardless of card height.
    final double spaceAbove = rect == null ? 0 : (rect.top - safeTop - gap);
    final double spaceBelow =
        rect == null ? 0 : ((screenSize.height - safeBottom) - rect.bottom - gap);
    final bool placeAbove = rect != null && spaceAbove >= spaceBelow;

    final double? cardTop = rect == null
        ? screenSize.height * 0.24
        : placeAbove
            ? null
            : (rect.bottom + gap).clamp(safeTop, screenSize.height - safeBottom - 120);
    final double? cardBottom = rect == null
        ? null
        : placeAbove
            ? (screenSize.height - rect.top + gap)
                .clamp(safeBottom, screenSize.height - safeTop - 120)
            : null;
    final double maxCardHeight = rect == null
        ? screenSize.height * 0.62
        : (placeAbove ? spaceAbove : spaceBelow)
            .clamp(140.0, screenSize.height * 0.62);

    return Positioned.fill(
      child: Material(
        color: Colors.transparent,
        child: Stack(
          children: [
            // Full-screen dimmed scrim with smoothly gliding rounded cutout
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _next,
              child: rect == null
                  ? CustomPaint(
                      size: screenSize,
                      painter: _SpotlightScrimPainter(
                        cutout: null,
                        scrimColor: const Color(0xBC1E1D2B),
                        ringColor: colors.primary,
                        innerGlowColor: colors.surfaceContainerLowest,
                      ),
                    )
                  : TweenAnimationBuilder<Rect?>(
                      tween: RectTween(begin: rect, end: rect),
                      duration: const Duration(milliseconds: 280),
                      curve: Curves.easeOutCubic,
                      builder: (context, animatedRect, _) {
                        return CustomPaint(
                          size: screenSize,
                          painter: _SpotlightScrimPainter(
                            cutout: animatedRect,
                            scrimColor: const Color(0xBC1E1D2B),
                            ringColor: colors.primary,
                            innerGlowColor: colors.surfaceContainerLowest,
                          ),
                        );
                      },
                    ),
            ),

            // Floating editorial explanation dialog positioned strictly clear of cutout
            Positioned(
              left: UkweliSpacing.lg,
              right: UkweliSpacing.lg,
              top: cardTop,
              bottom: cardBottom,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxHeight: maxCardHeight),
                child: Container(
                  padding: const EdgeInsets.all(UkweliSpacing.lg),
                  decoration: BoxDecoration(
                    color: colors.surfaceContainerLowest,
                    borderRadius: BorderRadius.circular(UkweliSpacing.cardRadius),
                    border: Border.all(
                      color: colors.primary.withValues(alpha: 0.45),
                      width: 1.5,
                    ),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x331E1D2B),
                        blurRadius: 20,
                        offset: Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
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
                              color: colors.primaryContainer,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(step.icon, size: 14, color: colors.primary),
                                const SizedBox(width: 6),
                                Text(
                                  '${_index + 1} of ${widget.steps.length}',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: colors.onPrimaryContainer,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Spacer(),
                          TtsListenButton(
                            itemId: step.id,
                            ttsService: widget.ttsService,
                            onPlay: _listenCurrentStep,
                            label: 'Listen',
                            compact: true,
                          ),
                        ],
                      ),
                      const SizedBox(height: UkweliSpacing.sm),
                      Flexible(
                        child: SingleChildScrollView(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(step.title, style: theme.textTheme.titleLarge),
                              const SizedBox(height: 6),
                              Text(
                                step.description,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: UkweliSpacing.md),
                      Row(
                        children: [
                          TextButton(
                            onPressed: _skip,
                            style: TextButton.styleFrom(
                              minimumSize: const Size(48, 42),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 10),
                            ),
                            child: const Text('Skip'),
                          ),
                          const Spacer(),
                          if (_index > 0) ...[
                            OutlinedButton(
                              onPressed: _previous,
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(48, 42),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                ),
                              ),
                              child: const Text('Back'),
                            ),
                            const SizedBox(width: UkweliSpacing.sm),
                          ],
                          FilledButton(
                            onPressed: _next,
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(48, 42),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 18),
                            ),
                            child: Text(isLast ? 'Done' : 'Next'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SpotlightScrimPainter extends CustomPainter {
  const _SpotlightScrimPainter({
    required this.cutout,
    required this.scrimColor,
    required this.ringColor,
    required this.innerGlowColor,
  });

  final Rect? cutout;
  final Color scrimColor;
  final Color ringColor;
  final Color innerGlowColor;

  @override
  void paint(Canvas canvas, Size size) {
    final fullPath = Path()..addRect(Offset.zero & size);
    final scrimPaint = Paint()..color = scrimColor;

    if (cutout == null) {
      canvas.drawPath(fullPath, scrimPaint);
      return;
    }

    final rrect = RRect.fromRectAndRadius(cutout!, const Radius.circular(16));
    final holePath = Path()..addRRect(rrect);
    final combined = Path.combine(PathOperation.difference, fullPath, holePath);
    canvas.drawPath(combined, scrimPaint);

    // Crisp outer highlight ring around the spotlighted section
    final outerRing = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0
      ..color = ringColor;
    canvas.drawRRect(rrect, outerRing);

    final innerRing = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = innerGlowColor.withValues(alpha: 0.85);
    canvas.drawRRect(rrect.deflate(2.0), innerRing);
  }

  @override
  bool shouldRepaint(covariant _SpotlightScrimPainter oldDelegate) {
    return oldDelegate.cutout != cutout || oldDelegate.scrimColor != scrimColor;
  }
}
