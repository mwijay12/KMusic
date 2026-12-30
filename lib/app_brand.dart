import 'package:flutter/material.dart';

import 'theme/app_tokens.dart';

/// Audenic Music — premium local music, live radio and vertical videos.
const appName = 'Audenic Music';
const appTagline = 'Sound, elevated.';
const creatorName = 'MWIJAY DAVIE';
const creatorPhone = '0620641695';
const creatorWebsite = 'https://altra.tanzaniareach.com/';

/// Wordmark used across the app: a gold "A" sound-wave glyph followed by the
/// tracked AUDENIC MUSIC lettering.
class AppWordmark extends StatelessWidget {
  const AppWordmark({
    super.key,
    this.style,
    this.prefix = '',
    this.suffix = '',
    this.maxLines,
    this.overflow,
    this.gold = true,
  });

  final TextStyle? style;
  final String prefix, suffix;
  final int? maxLines;
  final TextOverflow? overflow;
  final bool gold;

  @override
  Widget build(BuildContext context) {
    final text = DefaultTextStyle.of(context).style.merge(style);
    final em = text.fontSize ?? 14;
    final p = context.palette;
    return Semantics(
      label: '$prefix$appName$suffix',
      excludeSemantics: true,
      child: Text.rich(
        TextSpan(
          children: [
            if (prefix.isNotEmpty) TextSpan(text: prefix),
            WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              baseline: TextBaseline.alphabetic,
              child: CustomPaint(
                size: Size(em * 0.92, em * 0.92),
                painter: _AudenicGlyph(
                  gold: gold,
                  fallback: text.color ?? p.textPrimary,
                ),
              ),
            ),
            TextSpan(
              text: 'UDENIC MUSIC',
              style: TextStyle(
                letterSpacing: em >= 20 ? 1.1 : 0.65,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (suffix.isNotEmpty) TextSpan(text: suffix),
          ],
        ),
        style: style,
        maxLines: maxLines,
        overflow: overflow,
      ),
    );
  }
}

/// Metallic champagne-gold "A" ribbon with three sound bars, matching the
/// launcher icon and the Android notification glyph.
class _AudenicGlyph extends CustomPainter {
  const _AudenicGlyph({required this.gold, required this.fallback});

  final bool gold;
  final Color fallback;

  static const _gradient = LinearGradient(
    colors: [Color(0xFFF7DFA8), Color(0xFFE8C17B), Color(0xFFC58F45)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static final _ribbon = Path()
    ..moveTo(3.0, 19.2)
    ..lineTo(10.4, 3.2)
    ..quadraticBezierTo(11.0, 2.0, 11.6, 3.2)
    ..lineTo(19.0, 19.2)
    ..moveTo(5.9, 14.8)
    ..lineTo(16.1, 14.8);

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.height / 22.0;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.15
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = fallback;
    if (gold) {
      paint.shader = _gradient.createShader(Offset.zero & const Size(22, 22));
    }
    canvas.save();
    canvas.scale(scale);
    canvas.drawPath(_ribbon, paint);
    // Sound bars in the negative space of the A.
    canvas.drawLine(const Offset(8.7, 12.1), const Offset(8.7, 16.4), paint);
    canvas.drawLine(const Offset(11.0, 9.8), const Offset(11.0, 16.4), paint);
    canvas.drawLine(const Offset(13.3, 12.1), const Offset(13.3, 16.4), paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_AudenicGlyph old) =>
      old.gold != gold || old.fallback != fallback;
}

/// Rounded brand emblem for splash / hero surfaces.
class AudenicEmblem extends StatelessWidget {
  const AudenicEmblem({super.key, this.size = 72});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.26),
        color: const Color(0xFF07080B),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFE8C17B).withValues(alpha: 0.18),
            blurRadius: size * 0.45,
            offset: Offset(0, size * 0.08),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(size * 0.26),
        child: Image.asset(
          'assets/audenic_launcher.png',
          width: size,
          height: size,
          fit: BoxFit.cover,
        ),
      ),
    );
  }
}
