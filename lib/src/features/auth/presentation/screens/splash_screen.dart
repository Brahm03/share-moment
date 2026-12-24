import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:share_moment/src/core/consts/theme/zest.dart';
import 'package:share_moment/src/core/localization/app_localizations.dart';
import 'package:share_moment/src/features/auth/presentation/screens/auth_gate.dart';
import 'package:share_moment/widgets/zest_widgets.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  static const _introDuration = Duration(milliseconds: 1150);
  static const _holdDuration = Duration(milliseconds: 650);

  late final AnimationController _intro;
  late final AnimationController _ambient;

  late final Animation<double> _logoScale;
  late final Animation<double> _logoFade;
  late final Animation<double> _ringProgress;
  late final Animation<double> _textFade;
  late final Animation<Offset> _textSlide;
  late final Animation<double> _footerFade;

  Timer? _timer;
  bool _navigated = false;

  @override
  void initState() {
    super.initState();
    _intro = AnimationController(vsync: this, duration: _introDuration);
    _ambient = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..repeat(reverse: true);

    _logoScale = Tween<double>(begin: 0.68, end: 1.0).animate(
      CurvedAnimation(
        parent: _intro,
        curve: const Interval(0.0, 0.72, curve: Curves.easeOutBack),
      ),
    );
    _logoFade = CurvedAnimation(
      parent: _intro,
      curve: const Interval(0.0, 0.45, curve: Curves.easeOut),
    );
    _ringProgress = CurvedAnimation(
      parent: _intro,
      curve: const Interval(0.15, 0.85, curve: Curves.easeInOutCubic),
    );
    _textFade = CurvedAnimation(
      parent: _intro,
      curve: const Interval(0.42, 0.88, curve: Curves.easeOut),
    );
    _textSlide = Tween<Offset>(
      begin: const Offset(0, 0.30),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _intro,
        curve: const Interval(0.42, 0.92, curve: Curves.easeOutCubic),
      ),
    );
    _footerFade = CurvedAnimation(
      parent: _intro,
      curve: const Interval(0.68, 1.0, curve: Curves.easeOut),
    );

    _intro.forward();
    _timer = Timer(_introDuration + _holdDuration, _goToApp);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _intro.dispose();
    _ambient.dispose();
    super.dispose();
  }

  void _goToApp() {
    if (!mounted || _navigated) return;
    _navigated = true;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 520),
        pageBuilder: (_, _, _) => const AuthGate(),
        transitionsBuilder: (_, animation, _, child) => FadeTransition(
          opacity: CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
          child: child,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Z.isDark;
    return Scaffold(
      backgroundColor: Z.canvas,
      body: Stack(
        fit: StackFit.expand,
        children: [
          AnimatedBuilder(
            animation: _ambient,
            builder: (context, _) {
              final pulse = 0.85 + 0.25 * math.sin(_ambient.value * math.pi);
              return Stack(
                children: [
                  Positioned(
                    top: -90,
                    left: -70,
                    child: _GlowOrb(
                      size: 280 * pulse,
                      color: Z.primary.withValues(alpha: isDark ? 0.22 : 0.14),
                    ),
                  ),
                  Positioned(
                    bottom: -110,
                    right: -70,
                    child: _GlowOrb(
                      size: 310 * pulse,
                      color:
                          Z.tertiary.withValues(alpha: isDark ? 0.18 : 0.12),
                    ),
                  ),
                ],
              );
            },
          ),
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedBuilder(
                  animation: Listenable.merge([_intro, _ambient]),
                  builder: (context, child) {
                    final floatY = math.sin(_ambient.value * math.pi) * -5;
                    return Opacity(
                      opacity: _logoFade.value.clamp(0.0, 1.0),
                      child: Transform.translate(
                        offset: Offset(0, floatY),
                        child: Transform.scale(
                          scale: _logoScale.value,
                          child: SizedBox(
                            width: 168,
                            height: 168,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                CustomPaint(
                                  size: const Size(168, 168),
                                  painter: _HaloRingPainter(
                                    progress: _ringProgress.value,
                                    color: Z.primary,
                                    accent: Z.tertiary,
                                  ),
                                ),
                                child!,
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                  child: const ZLogo(size: 122, rotation: -0.04),
                ),
                const SizedBox(height: 18),
                FadeTransition(
                  opacity: _textFade,
                  child: SlideTransition(
                    position: _textSlide,
                    child: Column(
                      children: [
                        ShaderMask(
                          shaderCallback: (bounds) => LinearGradient(
                            colors: [
                              Z.ink,
                              Z.primary,
                            ],
                          ).createShader(bounds),
                          child: Text(
                            'Setlog',
                            style: Z.display(40, color: Colors.white),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          context.l10n.splashTagline,
                          style: Z.text(
                            14,
                            w: FontWeight.w600,
                            color: Z.ink2,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 34),
                child: FadeTransition(
                  opacity: _footerFade,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          valueColor: AlwaysStoppedAnimation<Color>(Z.primary),
                          backgroundColor: Z.primarySoft,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'SETLOG · LUMEN & ZEST',
                        style: Z.text(
                          10.5,
                          w: FontWeight.w800,
                          color: Z.ink3,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GlowOrb extends StatelessWidget {
  const _GlowOrb({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return ImageFiltered(
      imageFilter: ImageFilter.blur(sigmaX: 48, sigmaY: 48),
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(shape: BoxShape.circle, color: color),
      ),
    );
  }
}

class _HaloRingPainter extends CustomPainter {
  const _HaloRingPainter({
    required this.progress,
    required this.color,
    required this.accent,
  });

  final double progress;
  final Color color;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round
      ..shader = SweepGradient(
        colors: [
          color.withValues(alpha: 0.0),
          color.withValues(alpha: 0.75),
          accent.withValues(alpha: 0.85),
          color.withValues(alpha: 0.0),
        ],
      ).createShader(rect);

    canvas.drawArc(
      rect.deflate(6),
      -math.pi / 2,
      math.pi * 2 * progress.clamp(0.0, 1.0),
      false,
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _HaloRingPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.color != color ||
      oldDelegate.accent != accent;
}
