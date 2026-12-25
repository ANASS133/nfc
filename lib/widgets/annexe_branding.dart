import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Official color tokens matching the Annexe Digitalisee institutional design.
abstract final class AnnexePalette {
  static const Color emerald = Color(0xFF006847);
  static const Color emeraldDark = Color(0xFF005137);
  static const Color crimsonDot = Color(0xFFC1272D);
  static const Color ivoryBackground = Color(0xFFF5F6F2);
  static const Color cardBorder = Color(0xFFE1E6DE);
  static const Color inputBorder = Color(0xFFD5DBD2);
  static const Color roseErrorBg = Color(0xFFFDF2F2);
  static const Color roseErrorBorder = Color(0xFFE5B8B8);
  static const Color roseErrorText = Color(0xFF8B2626);
}

/// Crisp vector 8-pointed Moroccan Zellij / Rub el Hizb star emblem with crimson center.
class ZellijStarEmblem extends StatelessWidget {
  const ZellijStarEmblem({super.key, this.size = 40});

  final double size;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: const _ZellijStarPainter(),
    );
  }
}

class _ZellijStarPainter extends CustomPainter {
  const _ZellijStarPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final side = size.width * 0.62;
    final strokeWidth = (size.width * 0.085).clamp(1.6, 4.0);

    final strokePaint = Paint()
      ..color = AnnexePalette.emerald
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeJoin = StrokeJoin.miter;

    final innerFill = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;

    // Draw two overlapping rotated squares (Rub el Hizb)
    for (final angle in [0.0, math.pi / 4]) {
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(angle);
      final rect = Rect.fromCenter(
        center: Offset.zero,
        width: side,
        height: side,
      );
      canvas.drawRect(rect, innerFill);
      canvas.drawRect(rect, strokePaint);
      canvas.restore();
    }

    // Inner octagon-like clear center + crimson dot
    canvas.drawCircle(center, side * 0.34, Paint()..color = Colors.white);
    canvas.drawCircle(
      center,
      side * 0.22,
      Paint()..color = AnnexePalette.crimsonDot,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Subtle guilloché wave backdrop matching the Annexe Digitalisee institutional canvas.
class GuillocheBackdrop extends StatelessWidget {
  const GuillocheBackdrop({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (isDark) return child;

    return Stack(
      children: [
        const Positioned.fill(
          child: RepaintBoundary(
            child: CustomPaint(painter: _GuillochePainter()),
          ),
        ),
        child,
      ],
    );
  }
}

class _GuillochePainter extends CustomPainter {
  const _GuillochePainter();

  @override
  void paint(Canvas canvas, Size size) {
    // Soft ivory-to-sage base gradient
    final bgPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFF8F9F6), Color(0xFFF2F4EE), Color(0xFFF5F3EC)],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, bgPaint);

    final greenWave = Paint()
      ..color = AnnexePalette.emerald.withValues(alpha: 0.055)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    final sandWave = Paint()
      ..color = const Color(0xFFB59B65).withValues(alpha: 0.065)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    // Flowing guilloché curves across the lower/diagonal canvas
    const waveCount = 14;
    for (var i = 0; i < waveCount; i++) {
      final path = Path();
      final yOffset = size.height * (0.48 + i * 0.032);
      path.moveTo(-20, yOffset);
      path.cubicTo(
        size.width * 0.28,
        yOffset - size.height * 0.14 + i * 4,
        size.width * 0.65,
        yOffset + size.height * 0.12 - i * 3,
        size.width + 20,
        yOffset - size.height * 0.18,
      );
      canvas.drawPath(path, i.isEven ? greenWave : sandWave);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
