import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app_brand.dart';
import '../theme/app_tokens.dart';

/// Audenic's animated launch splash: the gold emblem rises into a soft glow,
/// the wordmark letters stagger in, equalizer bars dance, and a hairline
/// progress track fills before the splash fades into the app.
///
/// All motion is finite so widget tests and accessibility reduced-motion
/// settings can settle cleanly.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key, required this.onFinished});

  /// Called once the splash has fully faded out.
  final VoidCallback onFinished;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  late final AnimationController _entrance;
  late final AnimationController _fade;
  bool _finishing = false;
  bool _reducedMotionHandled = false;

  @override
  void initState() {
    super.initState();
    _entrance = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2100),
    );
    _fade = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
    _entrance.addStatusListener(_onEntranceStatus);
    _entrance.forward();
  }

  void _onEntranceStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) _startFinish();
  }

  void _startFinish() {
    if (_finishing) return;
    _finishing = true;
    _fade.forward().then((_) {
      if (mounted) widget.onFinished();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context) && !_reducedMotionHandled) {
      _reducedMotionHandled = true;
      _entrance.stop();
      _entrance.value = 1.0;
      _startFinish();
    }
  }

  @override
  void dispose() {
    _entrance.dispose();
    _fade.dispose();
    super.dispose();
  }

  Animation<double> _interval(double start, double end,
      {Curve curve = Curves.easeOutCubic}) {
    return CurvedAnimation(
      parent: _entrance,
      curve: Interval(start, end, curve: curve),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return FadeTransition(
      opacity: Tween(begin: 1.0, end: 0.0).animate(
        CurvedAnimation(parent: _fade, curve: Curves.easeInCubic),
      ),
      child: Container(
        color: p.canvas,
        child: Stack(
          children: [
            // Soft champagne glow behind the emblem.
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(0, -0.18),
                    radius: 0.55,
                    colors: [
                      p.brandAccent.withValues(alpha: 0.14),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _EmblemReveal(entrance: _interval(0.0, 0.34)),
                  const SizedBox(height: 30),
                  _WordmarkReveal(entrance: _entrance),
                  const SizedBox(height: 12),
                  FadeTransition(
                    opacity: _interval(0.55, 0.8),
                    child: Text(
                      appTagline.toUpperCase(),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 3.2,
                        color: p.textMuted,
                      ),
                    ),
                  ),
                  const SizedBox(height: 26),
                  FadeTransition(
                    opacity: _interval(0.45, 0.7),
                    child: _SplashBars(animation: _entrance, color: p.brandAccent),
                  ),
                ],
              ),
            ),
            // Hairline progress track pinned to the bottom edge.
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: AnimatedBuilder(
                animation: _entrance,
                builder: (context, _) {
                  return LayoutBuilder(
                    builder: (context, constraints) {
                      return SizedBox(
                        width: constraints.maxWidth * _entrance.value,
                        height: 2,
                        child: ColoredBox(color: p.brandAccent),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Emblem with two pulse rings expanding behind it.
class _EmblemReveal extends StatelessWidget {
  const _EmblemReveal({required this.entrance});

  final Animation<double> entrance;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return FadeTransition(
      opacity: entrance,
      child: ScaleTransition(
        scale: Tween(begin: 0.82, end: 1.0).animate(entrance),
        child: SizedBox(
          width: 132,
          height: 132,
          child: Stack(
            alignment: Alignment.center,
            children: [
              for (final (start, end) in [(0.08, 0.55), (0.3, 0.8)])
                AnimatedBuilder(
                  animation: entrance,
                  builder: (context, _) {
                    final t = (((entrance.value - start) / (end - start))
                        .clamp(0.0, 1.0))
                        .toDouble();
                    return Opacity(
                      opacity: (1 - t) * 0.5,
                      child: Transform.scale(
                        scale: 0.7 + t * 0.75,
                        child: Container(
                          width: 104,
                          height: 104,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: p.brandAccent.withValues(alpha: 0.5),
                              width: 1,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              const AudenicEmblem(size: 96),
            ],
          ),
        ),
      ),
    );
  }
}

/// "AUDENIC MUSIC" lettering staggering into place.
class _WordmarkReveal extends StatelessWidget {
  const _WordmarkReveal({required this.entrance});

  final Animation<double> entrance;

  static const _letters = 'AUDENIC';

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(_letters.length, (i) {
            final animation = CurvedAnimation(
              parent: entrance,
              curve: Interval(
                0.22 + i * 0.045,
                0.42 + i * 0.045,
                curve: Curves.easeOutCubic,
              ),
            );
            return FadeTransition(
              opacity: animation,
              child: SlideTransition(
                position: Tween(
                  begin: const Offset(0, 0.55),
                  end: Offset.zero,
                ).animate(animation),
                child: Text(
                  _letters[i],
                  style: TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 5,
                    color: p.textPrimary,
                  ),
                ),
              ),
            );
          }),
        ),
        FadeTransition(
          opacity: CurvedAnimation(
            parent: entrance,
            curve: const Interval(0.58, 0.82, curve: Curves.easeOutCubic),
          ),
          child: Padding(
            padding: const EdgeInsets.only(top: 5, left: 5),
            child: Text(
              'MUSIC',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 8,
                color: p.brandAccent,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Five gold equalizer bars dancing while the splash entrance is running.
class _SplashBars extends StatelessWidget {
  const _SplashBars({required this.animation, required this.color});

  final Animation<double> animation;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      builder: (context, _) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: List.generate(5, (i) {
            final wave = (animation.value * 4 + i * 0.19) % 1.0;
            final factor = 0.3 +
                0.7 * (0.5 + 0.5 * math.sin(wave * math.pi * 2));
            return Padding(
              padding: EdgeInsets.only(right: i == 4 ? 0 : 4),
              child: Container(
                width: 3,
                height: 18 * factor,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(1.5),
                ),
              ),
            );
          }),
        );
      },
    );
  }
}
