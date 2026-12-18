import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:tennisbot_core/tennisbot_core.dart';

/// High-contrast outdoor-readable top-down half-court map showing:
/// - Official ITF court lines, net bar, and fence boundary
/// - Lit-up "seen court" coverage cells from the camera's live FOV
/// - Walk/drive breadcrumb trail and current phone/robot arrow
/// - Persistent mapped tennis balls (with live in-view highlight), basket, & people
class CourtMapView extends StatelessWidget {
  final CourtMapSnapshot snapshot;
  final CourtStartPreset startPreset;
  final VoidCallback onCycleStartPreset;
  final VoidCallback onResetMap;
  final void Function(double xM, double yM)? onTapCourt;
  final bool showHeader;

  const CourtMapView({
    super.key,
    required this.snapshot,
    required this.startPreset,
    required this.onCycleStartPreset,
    required this.onResetMap,
    this.onTapCourt,
    this.showHeader = true,
  });

  @override
  Widget build(BuildContext context) {
    final seenPct = snapshot.coveragePct.clamp(0.0, 100.0).toStringAsFixed(0);
    final nBalls = snapshot.balls.length;
    final nFences = snapshot.mappedFences.length;
    final hasBasket = snapshot.basket != null;

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF0A1220),
        border: Border.all(color: const Color(0xFF1E293B), width: 1),
        borderRadius: BorderRadius.circular(8),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          if (showHeader)
            // Compact stats & 1-tap start/reset bar
            Container(
              width: double.infinity,
              color: const Color(0xFF0F172A),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 6,
                runSpacing: 4,
                children: [
                  Text(
                    'COURT MAP · Seen $seenPct% · $nBalls ball${nBalls == 1 ? "" : "s"}'
                    '${nFences > 0 ? " · $nFences fence" : ""}'
                    '${hasBasket ? " · Basket" : ""}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFFE2E8F0),
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      InkWell(
                        onTap: onCycleStartPreset,
                        borderRadius: BorderRadius.circular(4),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 3),
                          decoration: BoxDecoration(
                            color: const Color(0xFF1E293B),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            'Start: ${startPreset.label}',
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF38BDF8),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      InkWell(
                        onTap: onResetMap,
                        borderRadius: BorderRadius.circular(4),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 3),
                          decoration: BoxDecoration(
                            color: const Color(0xFF1E293B),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: const Text(
                            'Reset',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFFF8FAFC),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

          // Live Top-Down Half-Court Canvas (tap anywhere to place starting position!)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  return GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapDown: onTapCourt == null
                        ? null
                        : (details) {
                            final w = constraints.maxWidth;
                            final h = constraints.maxHeight;
                            if (w < 20 || h < 20) return;
                            final maxX = math.max(18.5, snapshot.fenceXmax + 0.4);
                            final minY =
                                math.min(-9.2, snapshot.fenceYright - 0.3);
                            final maxY =
                                math.max(9.2, snapshot.fenceYleft + 0.3);
                            final worldW = maxY - minY;
                            final worldH = maxX;
                            final scale = math.min(w / worldW, h / worldH);
                            if (scale <= 1e-4) return;
                            final originX = 0.5 * (w - worldW * scale);
                            final originY = 0.5 * (h - worldH * scale);
                            final wy = minY +
                                (details.localPosition.dx - originX) / scale;
                            final wx =
                                (details.localPosition.dy - originY) / scale;
                            onTapCourt!(
                              wx.clamp(0.30, snapshot.fenceXmax - 0.30),
                              wy.clamp(snapshot.fenceYright + 0.30,
                                  snapshot.fenceYleft - 0.30),
                            );
                          },
                    child: CustomPaint(
                      size: Size.infinite,
                      painter: CourtMapPainter(snapshot: snapshot),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class CourtMapPainter extends CustomPainter {
  final CourtMapSnapshot snapshot;

  const CourtMapPainter({required this.snapshot});

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width < 20 || size.height < 20) return;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    try {
      _paintClipped(canvas, size);
    } finally {
      canvas.restore();
    }
  }

  void _paintClipped(Canvas canvas, Size size) {

    final maxX = math.max(18.5, snapshot.fenceXmax + 0.4);
    final minY = math.min(-9.2, snapshot.fenceYright - 0.3);
    final maxY = math.max(9.2, snapshot.fenceYleft + 0.3);
    final worldW = maxY - minY;
    final worldH = maxX;

    // Fit half-court with true 1:1 metre aspect ratio inside available widget space
    final scale = math.min(size.width / worldW, size.height / worldH);
    final drawW = worldW * scale;
    final drawH = worldH * scale;
    final originX = 0.5 * (size.width - drawW);
    final originY = 0.5 * (size.height - drawH);

    // Right-handed court -> screen:
    // Net (X=0) at top, Back Fence (+X) at bottom, -Y left, +Y right (zero mirroring!)
    Offset toPx(double wx, double wy) {
      return Offset(
        originX + (wy - minY) * scale,
        originY + wx * scale,
      );
    }

    // 1. Court runoff enclosure & blue ITF playing surface
    final fenceRect = Rect.fromPoints(
      toPx(0.0, snapshot.fenceYright),
      toPx(snapshot.fenceXmax, snapshot.fenceYleft),
    );
    canvas.drawRect(
      fenceRect,
      Paint()..color = const Color(0xFF0F2138),
    );

    final playRect = Rect.fromPoints(
      toPx(0.0, -5.485),
      toPx(11.885, 5.485),
    );
    canvas.drawRect(
      playRect,
      Paint()..color = const Color(0xFF1D4E89),
    );

    // 2. Seen-court coverage cells (brightens everywhere the camera has scanned)
    final cols = snapshot.gridCols;
    final rows = snapshot.gridRows;
    final cellM = snapshot.cellSizeM;
    final cellPx = cellM * scale;
    final seenPaint = Paint()..style = PaintingStyle.fill;
    for (int col = 0; col < cols; col++) {
      final wx0 = col * cellM;
      if (wx0 >= snapshot.fenceXmax) continue;
      for (int row = 0; row < rows; row++) {
        final heat = snapshot.seenCells[col * rows + row];
        if (heat <= 0) continue;
        final wy0 = CourtMapTracker.kMinY + row * cellM;
        if (wy0 + cellM <= snapshot.fenceYright || wy0 >= snapshot.fenceYleft) {
          continue;
        }
        final alpha = (0.12 + 0.24 * (heat / 255.0)).clamp(0.0, 0.40);
        seenPaint.color = const Color(0xFF34D399).withValues(alpha: alpha);
        final tl = toPx(wx0, wy0);
        canvas.drawRect(
          Rect.fromLTWH(tl.dx, tl.dy, cellPx + 0.5, cellPx + 0.5),
          seenPaint,
        );
      }
    }

    // 3. Official ITF white painted court lines
    final linePaint = Paint()
      ..color = const Color(0xFFE2E8F0)
      ..strokeWidth = math.max(1.2, 0.08 * scale)
      ..style = PaintingStyle.stroke;

    // Doubles boundary + baseline
    canvas.drawRect(playRect, linePaint);
    // Singles sidelines (±4.115 m)
    canvas.drawLine(toPx(0.0, -4.115), toPx(11.885, -4.115), linePaint);
    canvas.drawLine(toPx(0.0, 4.115), toPx(11.885, 4.115), linePaint);
    // Service line (X = 6.400 m)
    canvas.drawLine(toPx(6.400, -4.115), toPx(6.400, 4.115), linePaint);
    // Center service line (Y = 0, X = 0..6.400 m)
    canvas.drawLine(toPx(0.0, 0.0), toPx(6.400, 0.0), linePaint);
    // Center baseline tick
    canvas.drawLine(toPx(11.65, 0.0), toPx(11.885, 0.0), linePaint);

    // Outer fence border
    canvas.drawRect(
      fenceRect,
      Paint()
        ..color = const Color(0xFF475569)
        ..strokeWidth = 1.4
        ..style = PaintingStyle.stroke,
    );

    // Net line along X = 0 (spans ±6.40 m net posts)
    canvas.drawLine(
      toPx(0.0, -6.40),
      toPx(0.0, 6.40),
      Paint()
        ..color = const Color(0xFFF97316)
        ..strokeWidth = 3.0
        ..strokeCap = StrokeCap.round,
    );
    _drawTag(canvas, 'NET', toPx(0.0, 0.0) + const Offset(0, 2),
        const Color(0xFFFDBA74));

    // 4. Persistent mapped fence segments (translucent amber-orange glow + crisp wall bar)
    if (snapshot.mappedFences.isNotEmpty) {
      final fenceGlow = Paint()
        ..color = const Color(0x44F97316)
        ..strokeWidth = 6.5
        ..strokeCap = StrokeCap.round;
      final fenceCore = Paint()
        ..color = const Color(0xFFFB923C)
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round;
      for (final seg in snapshot.mappedFences) {
        final a = toPx(seg.x0, seg.y0);
        final b = toPx(seg.x1, seg.y1);
        canvas.drawLine(a, b, fenceGlow);
        canvas.drawLine(a, b, fenceCore);
      }
    }

    // 4b. Live detected painted court lines (sky-blue) & live fence bases (bright orange)
    if (snapshot.liveCourtLines.isNotEmpty) {
      final liveLinePaint = Paint()
        ..color = const Color(0xFF38BDF8)
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round;
      final liveFencePaint = Paint()
        ..color = const Color(0xFFFF7A1A)
        ..strokeWidth = 3.2
        ..strokeCap = StrokeCap.round;
      for (final seg in snapshot.liveCourtLines) {
        canvas.drawLine(
          toPx(seg.x0, seg.y0),
          toPx(seg.x1, seg.y1),
          seg.cls == 1 ? liveFencePaint : liveLinePaint,
        );
      }
    }

    // 5. Live camera field-of-view cone from current position
    final posPx = toPx(snapshot.xM, snapshot.yM);
    final halfFov = 0.5 * snapshot.hfovDeg * math.pi / 180.0;
    const coneRangeM = 7.5;
    final fovPath = Path()..moveTo(posPx.dx, posPx.dy);
    const steps = 14;
    for (int i = 0; i <= steps; i++) {
      final ang = snapshot.thetaRad - halfFov + (2.0 * halfFov) * (i / steps);
      final wx = snapshot.xM + coneRangeM * math.cos(ang);
      final wy = snapshot.yM + coneRangeM * math.sin(ang);
      final p = toPx(wx, wy);
      fovPath.lineTo(p.dx, p.dy);
    }
    fovPath.close();
    canvas.drawPath(
      fovPath,
      Paint()..color = const Color(0x28CCFF00),
    );
    canvas.drawPath(
      fovPath,
      Paint()
        ..color = const Color(0x55CCFF00)
        ..strokeWidth = 1.0
        ..style = PaintingStyle.stroke,
    );

    // 6. Walk / drive breadcrumb trail
    if (snapshot.trail.length >= 2) {
      final trailPath = Path();
      final p0 = toPx(snapshot.trail.first.xM, snapshot.trail.first.yM);
      trailPath.moveTo(p0.dx, p0.dy);
      for (int i = 1; i < snapshot.trail.length; i++) {
        final pi = toPx(snapshot.trail[i].xM, snapshot.trail[i].yM);
        trailPath.lineTo(pi.dx, pi.dy);
      }
      canvas.drawPath(
        trailPath,
        Paint()
          ..color = const Color(0xAA22D3EE)
          ..strokeWidth = 2.0
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }

    // 7. Standing ball basket (amber ring + B badge)
    final basket = snapshot.basket;
    if (basket != null) {
      final bp = toPx(basket.xM, basket.yM);
      canvas.drawCircle(
        bp,
        math.max(8.0, 0.90 * scale),
        Paint()..color = const Color(0x22F59E0B),
      );
      canvas.drawCircle(
        bp,
        math.max(5.5, 0.30 * scale),
        Paint()..color = const Color(0xFFF59E0B),
      );
      canvas.drawCircle(
        bp,
        math.max(5.5, 0.30 * scale),
        Paint()
          ..color = Colors.white
          ..strokeWidth = 1.4
          ..style = PaintingStyle.stroke,
      );
      _drawTag(canvas, 'B', bp + const Offset(0, -14), const Color(0xFFFBBF24));
    }

    // 8. Live people (red safety halo)
    for (final person in snapshot.livePeople) {
      final pp = toPx(person.xM, person.yM);
      canvas.drawCircle(
        pp,
        math.max(10.0, 1.0 * scale),
        Paint()..color = const Color(0x33FF3B30),
      );
      canvas.drawCircle(pp, 4.5, Paint()..color = const Color(0xFFFF3B30));
    }

    // 9. Persistent mapped tennis balls (optic yellow; glowing halo if seen right now)
    final ballR = math.max(3.6, 0.18 * scale).clamp(3.6, 6.5);
    for (final b in snapshot.balls) {
      final bp = toPx(b.xM, b.yM);
      if (b.seenNow) {
        canvas.drawCircle(
          bp,
          ballR + 3.0,
          Paint()
            ..color = const Color(0x99FFFFFF)
            ..strokeWidth = 1.3
            ..style = PaintingStyle.stroke,
        );
      }
      canvas.drawCircle(
        bp,
        ballR,
        Paint()..color = const Color(0xFFCCFF00),
      );
      canvas.drawCircle(
        bp,
        ballR,
        Paint()
          ..color = const Color(0xFF0F172A)
          ..strokeWidth = 1.0
          ..style = PaintingStyle.stroke,
      );
    }

    // 10. Live You / Robot directional arrow at (xM, yM, thetaRad)
    // Court direction (cos th, sin th) maps directly to screen (sin th, cos th)
    final dirX = math.sin(snapshot.thetaRad);
    final dirY = math.cos(snapshot.thetaRad);
    final perpX = -dirY;
    final perpY = dirX;
    final tip = Offset(posPx.dx + dirX * 11.0, posPx.dy + dirY * 11.0);
    final tailL = Offset(
      posPx.dx - dirX * 7.0 + perpX * 6.5,
      posPx.dy - dirY * 7.0 + perpY * 6.5,
    );
    final tailR = Offset(
      posPx.dx - dirX * 7.0 - perpX * 6.5,
      posPx.dy - dirY * 7.0 - perpY * 6.5,
    );
    final arrowPath = Path()
      ..moveTo(tip.dx, tip.dy)
      ..lineTo(tailL.dx, tailL.dy)
      ..lineTo(posPx.dx - dirX * 3.0, posPx.dy - dirY * 3.0)
      ..lineTo(tailR.dx, tailR.dy)
      ..close();

    canvas.drawPath(arrowPath, Paint()..color = const Color(0xFFFFFFFF));
    canvas.drawPath(
      arrowPath,
      Paint()
        ..color = const Color(0xFF0F172A)
        ..strokeWidth = 1.4
        ..style = PaintingStyle.stroke,
    );
  }

  void _drawTag(Canvas canvas, String text, Offset center, Color color) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: 9.5,
          fontWeight: FontWeight.bold,
          backgroundColor: const Color(0x990A1220),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(center.dx - 0.5 * tp.width, center.dy));
  }

  @override
  bool shouldRepaint(covariant CourtMapPainter oldDelegate) => true;
}
