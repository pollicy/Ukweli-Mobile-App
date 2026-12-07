import 'package:material_ui/material_ui.dart';

import '../../../core/theme/ukweli_theme.dart';

/// Calm, branded start screen shown every time Ukweli opens before entering
/// the home page (and during initial startup).
class UkweliSplashScreen extends StatefulWidget {
  const UkweliSplashScreen({super.key});

  @override
  State<UkweliSplashScreen> createState() => _UkweliSplashScreenState();
}

class _UkweliSplashScreenState extends State<UkweliSplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fade;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    )..forward();
    _fade = CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic);
    _scale = Tween<double>(begin: 0.94, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Scaffold(
      backgroundColor: colors.surface,
      body: SafeArea(
        child: Center(
          child: FadeTransition(
            opacity: _fade,
            child: ScaleTransition(
              scale: _scale,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: UkweliSpacing.xxl,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(28),
                      child: Image.asset(
                        'assets/images/ukweli_splash.png',
                        width: 220,
                        height: 220,
                        fit: BoxFit.cover,
                        semanticLabel:
                            'Ukweli emblem showing a dignified Ugandan woman with a woven terracotta basket, botanical leaves, and protective shield.',
                      ),
                    ),
                    const SizedBox(height: UkweliSpacing.lg),
                    Text(
                      'Ukweli',
                      style: theme.textTheme.headlineLarge?.copyWith(
                        fontSize: 38,
                        letterSpacing: 0.4,
                        height: 1.1,
                      ),
                    ),
                    const SizedBox(height: UkweliSpacing.xs),
                    Text(
                      'created by Pollicy',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                        letterSpacing: 0.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
