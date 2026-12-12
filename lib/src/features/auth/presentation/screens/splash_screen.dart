import 'dart:async';

import 'package:flutter/material.dart';
import 'package:share_moment/src/core/consts/theme/zest.dart';
import 'package:share_moment/src/features/auth/presentation/screens/auth_gate.dart';
import 'package:share_moment/widgets/zest_widgets.dart';

/// Splash-экран: фирменный логотип плавно «всплывает» (scale + fade),
/// под ним проявляется название и подпись бренда, а затем экран уступает
/// место [AuthGate]. Анимация не блокирует загрузку — auth-состояние в это
/// время уже резолвится в [AuthBloc].
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  /// Общая длительность вводной анимации.
  static const _intro = Duration(milliseconds: 1100);

  /// Сколько splash висит на экране после проигрывания анимации.
  static const _hold = Duration(milliseconds: 700);

  late final AnimationController _controller;
  late final Animation<double> _logoScale;
  late final Animation<double> _logoFade;
  late final Animation<double> _textFade;
  late final Animation<Offset> _textSlide;
  late final Animation<double> _kickerFade;

  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: _intro);

    _logoScale = Tween<double>(begin: 0.62, end: 1).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0, 0.72, curve: Curves.easeOutBack),
      ),
    );
    _logoFade = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0, 0.45, curve: Curves.easeOut),
    );
    _textFade = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.42, 0.86, curve: Curves.easeOut),
    );
    _textSlide = Tween<Offset>(
      begin: const Offset(0, 0.35),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.42, 0.9, curve: Curves.easeOutCubic),
      ),
    );
    _kickerFade = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.66, 1, curve: Curves.easeOut),
    );

    _controller.forward();
    _timer = Timer(_intro + _hold, _goToApp);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _goToApp() {
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 520),
        pageBuilder: (_, _, _) => const AuthGate(),
        transitionsBuilder: (_, animation, _, child) =>
            FadeTransition(opacity: animation, child: child),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Z.bg,
      body: Stack(
        children: [
          // Лёгкое фирменное свечение за логотипом.
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  radius: 0.85,
                  colors: [
                    Z.primary.withValues(alpha: 0.10),
                    Z.primary.withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
          ),
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                FadeTransition(
                  opacity: _logoFade,
                  child: ScaleTransition(
                    scale: _logoScale,
                    child: const ZLogo(size: 132, rotation: -0.05, lip: 6),
                  ),
                ),
                const SizedBox(height: 26),
                FadeTransition(
                  opacity: _textFade,
                  child: SlideTransition(
                    position: _textSlide,
                    child: Column(
                      children: [
                        Text('Setlog', style: Z.display(38)),
                        const SizedBox(height: 8),
                        Text(
                          'Share moments that matter',
                          style: Z.text(
                            13.5,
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
            child: Padding(
              padding: const EdgeInsets.only(bottom: 48),
              child: FadeTransition(
                opacity: _kickerFade,
                child: SizedBox(
                  width: 26,
                  height: 26,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.6,
                    valueColor: AlwaysStoppedAnimation<Color>(Z.primary),
                    backgroundColor: Z.primarySoft,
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
