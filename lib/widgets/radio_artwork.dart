import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/radio_station.dart';
import '../theme/app_tokens.dart';

/// Station artwork with a graceful typographic fallback when no favicon
/// exists or the network is unavailable.
class RadioArtwork extends StatelessWidget {
  const RadioArtwork({
    super.key,
    required this.station,
    this.size = 52,
    this.radius,
    this.showLiveRing = false,
  });

  final RadioStation station;
  final double size;
  final double? radius;
  final bool showLiveRing;

  static const List<Color> _fallbackTones = [
    Color(0xFF3B2E1A),
    Color(0xFF2A2438),
    Color(0xFF1C3230),
    Color(0xFF3A2329),
    Color(0xFF222E42),
  ];

  Color _tone() {
    var hash = 0;
    for (final codeUnit in station.id.codeUnits) {
      hash = (hash * 31 + codeUnit) & 0xFFFFFFFF;
    }
    return _fallbackTones[hash % _fallbackTones.length];
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final r = radius ?? size * 0.26;
    final favicon = station.favicon;
    final child = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(r),
        color: _tone(),
        border: Border.all(
          color: showLiveRing ? p.brandAccent.withValues(alpha: 0.6) : p.border,
          width: 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      alignment: Alignment.center,
      child: favicon != null && favicon.startsWith('http')
          ? Image.network(
              favicon,
              width: size,
              height: size,
              fit: BoxFit.cover,
              filterQuality: FilterQuality.medium,
              errorBuilder: (_, _, _) => _Fallback(station: station, tone: _tone()),
              loadingBuilder: (context, child, progress) {
                if (progress == null) return child;
                return _Fallback(station: station, tone: _tone());
              },
            )
          : _Fallback(station: station, tone: _tone()),
    );
    if (!showLiveRing) return child;
    return Container(
      width: size + 6,
      height: size + 6,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: p.brandAccent.withValues(alpha: 0.10),
      ),
      child: Center(child: child),
    );
  }
}

class _Fallback extends StatelessWidget {
  const _Fallback({required this.station, required this.tone});

  final RadioStation station;
  final Color tone;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: tone,
      alignment: Alignment.center,
      child: Text(
        station.initials,
        style: const TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.5,
          color: Color(0xFFF2E1BE),
        ),
      ),
    );
  }
}

/// Animated equalizer bars for live radio playback.
class LiveEqualizer extends StatefulWidget {
  const LiveEqualizer({
    super.key,
    this.width = 16,
    this.height = 14,
    this.color = const Color(0xFFE8C17B),
    this.animate = true,
    this.barCount = 3,
  });

  final double width;
  final double height;
  final Color color;
  final bool animate;
  final int barCount;

  @override
  State<LiveEqualizer> createState() => _LiveEqualizerState();
}

class _LiveEqualizerState extends State<LiveEqualizer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 820),
    );
    if (widget.animate) _controller.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(LiveEqualizer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.animate && !_controller.isAnimating) {
      _controller.repeat(reverse: true);
    } else if (!widget.animate && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bars = widget.barCount > 0 ? widget.barCount : 1;
    final rawBarWidth = (widget.width - (bars - 1) * 2) / bars;
    final barWidth = rawBarWidth > 1 ? rawBarWidth : 1.0;
    return AnimatedBuilder(
      animation: _controller,
      builder: (_, _) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: List.generate(bars, (i) {
            final phase = (i * 0.27) % 1.0;
            final wave = ((_controller.value + phase) % 1.0);
            final factor = widget.animate
                ? 0.35 + 0.65 * (0.5 + 0.5 * math.sin(wave * math.pi))
                : 0.45;
            return Padding(
              padding: EdgeInsets.only(right: i == bars - 1 ? 0 : 2),
              child: Container(
                width: barWidth,
                height: widget.height * factor,
                decoration: BoxDecoration(
                  color: widget.color,
                  borderRadius: BorderRadius.circular(barWidth / 2),
                ),
              ),
            );
          }),
        );
      },
    );
  }
}
