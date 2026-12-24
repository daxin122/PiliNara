import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

/// The fallback: a Dart imitation of glass for Android, the web and iOS before 26.
///
/// It is not Apple's glass (no lens, no refraction, no press-lift), but it is close enough to keep one
/// design everywhere. The recipe:
///   * ONE BackdropFilter blur per glass surface (never one per item), inside a ClipRRect;
///   * a semi-opaque fill with a faint top-to-bottom gradient;
///   * a painted rim: a light gradient stroke plus a hairline dark stroke;
///   * a tight shadow with a negative spread, so it stays tight when the shape gets small.
class DartGlass extends StatelessWidget {
  const DartGlass({
    super.key,
    required this.child,
    this.radius = 24,
    this.tint,
    this.dark = false,
    this.blur = 18,
    this.padding = EdgeInsets.zero,
  });

  final Widget child;
  final double radius;
  final Color? tint;
  final bool dark;
  final double blur;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final shape = BorderRadius.circular(radius);
    final base = dark ? const Color(0xFF1C1C1E) : const Color(0xFFFFFFFF);
    final fill = tint == null
        ? base
        : Color.alphaBlend(tint!.withValues(alpha: 0.18), base);

    return RepaintBoundary(
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: shape,
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF000000)
                  .withValues(alpha: dark ? 0.35 : 0.14),
              blurRadius: 24,
              spreadRadius: -6,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: shape,
          child: BackdropFilter(
            filter: ui.ImageFilter.blur(sigmaX: blur, sigmaY: blur),
            child: CustomPaint(
              foregroundPainter: _RimPainter(radius: radius, dark: dark),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      fill.withValues(alpha: dark ? 0.52 : 0.62),
                      fill.withValues(alpha: dark ? 0.40 : 0.46),
                    ],
                  ),
                ),
                child: Padding(padding: padding, child: child),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RimPainter extends CustomPainter {
  _RimPainter({required this.radius, required this.dark});

  final double radius;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final outer = RRect.fromRectAndRadius(
      rect.deflate(0.5),
      Radius.circular(radius),
    );

    // Light catching the top edge, fading towards the bottom.
    final light = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          const Color(0xFFFFFFFF).withValues(alpha: dark ? 0.45 : 0.95),
          const Color(0xFFFFFFFF).withValues(alpha: 0.05),
          const Color(0xFFFFFFFF).withValues(alpha: dark ? 0.20 : 0.55),
        ],
        stops: const [0, 0.55, 1],
      ).createShader(rect);
    canvas.drawRRect(outer, light);

    // A hairline that separates the glass from a light background.
    final hairline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.5
      ..color = const Color(0xFF000000).withValues(alpha: dark ? 0.30 : 0.08);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(radius)),
      hairline,
    );
  }

  @override
  bool shouldRepaint(_RimPainter old) =>
      old.radius != radius || old.dark != dark;
}
