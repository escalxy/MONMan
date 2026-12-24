import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'app_info.dart';

/// The MONMan mark, drawn rather than shipped as an asset.
///
/// An "M" drawn as one monoline stroke through five points — up the left
/// stem, down to the middle vertex, up and down the right stem — with round
/// caps and round joins, mirror-symmetric about the vertical centre line.
///
/// `tool/generate_icons.py` rasterises this same M into the launcher, splash
/// and web icons, and those assets have been regenerated from it. Its
/// geometry is a copy of these numbers (duplicated, not shared, because one
/// side is Python and the other Dart), so keep the two in sync: change one,
/// change the other, then re-run the generator so the in-app logo and the
/// home-screen icon stay the same shape.
///
/// Vector, so it stays sharp at any size and picks up the theme's colours; an
/// asset would need a light and a dark copy at five densities.
class BrandGeometry {
  const BrandGeometry._();

  /// Stroke width, as a fraction of the canvas width. Lighter than the old
  /// X's 0.128 because an M has four strokes side by side: this keeps the
  /// two counters about 2 px open at 24 dp.
  static const thickness = 0.112;

  /// Distance from the centre line to each stem's centre line.
  static const halfWidth = 0.200;

  /// Centre-line heights, as fractions of the canvas height: where the stems
  /// start and end, and where the two diagonals meet. With the round caps
  /// the M spans 0.274–0.726 vertically, centred on the tile.
  static const top = 0.330;
  static const bottom = 0.670;
  static const vertex = 0.555;

  /// Superellipse exponent. 2 is an ellipse, ∞ is a square, 4.4 is the squircle.
  static const squircleN = 4.4;
  static const inset = 0.02;
}

/// A squircle tile with the M knocked into it.
///
/// Defaults invert with the theme — a black tile in light mode, a white tile in
/// dark — so the mark always sits at full contrast against the page. Pass [tile]
/// and [ink] to force the true brand colours instead (see [BrandMark.icon]).
class BrandMark extends StatelessWidget {
  const BrandMark({
    super.key,
    this.size = 40,
    this.tile,
    this.ink,
    this.radiusRim = true,
  });

  /// The brand colours: near-black tile, white M, hairline rim.
  const BrandMark.icon({super.key, this.size = 40})
      : tile = const Color(0xFF0E0E10),
        ink = Colors.white,
        radiusRim = true;

  final double size;
  final Color? tile;
  final Color? ink;

  /// A faint edge so a black tile stays visible on a black page.
  final bool radiusRim;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    // Glass's surface is see-through; an M knocked out in it would vanish
    // into the tile, so it takes the solid opposite of the tile instead.
    final surfaceInk = cs.surface.a < 1
        ? (cs.brightness == Brightness.dark ? Colors.black : Colors.white)
        : cs.surface;
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: _MarkPainter(
          tile: tile ?? cs.onSurface,
          ink: ink ?? surfaceInk,
          rim: radiusRim,
        ),
        isComplex: false,
      ),
    );
  }
}

class _MarkPainter extends CustomPainter {
  const _MarkPainter({required this.tile, required this.ink, required this.rim});

  final Color tile;
  final Color ink;
  final bool rim;

  @override
  void paint(Canvas canvas, Size size) {
    final tilePath = _squircle(size);
    canvas.drawPath(tilePath, Paint()..color = tile);

    if (rim) {
      canvas.drawPath(
        tilePath,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1, size.width * 0.008)
          ..color = ink.withValues(alpha: 0.10),
      );
    }

    canvas.drawPath(_mark(size), Paint()..color = ink..isAntiAlias = true);
  }

  /// |x/a|^n + |y/a|^n = 1, walked as a polygon.
  Path _squircle(Size size) {
    const n = BrandGeometry.squircleN;
    final a = size.width * (0.5 - BrandGeometry.inset);
    final c = size.width / 2;
    const e = 2.0 / n;
    const steps = 144;

    final path = Path();
    for (var i = 0; i < steps; i++) {
      final t = 2 * math.pi * i / steps;
      final ct = math.cos(t), st = math.sin(t);
      final x = c + a * _copySignPow(ct, e);
      final y = c + a * _copySignPow(st, e);
      i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
    }
    return path..close();
  }

  static double _copySignPow(double v, double e) =>
      math.pow(v.abs(), e).toDouble() * (v.isNegative ? -1 : 1);

  /// The M as one filled outline: the union of one capsule per segment of
  /// the stroke, which is exactly that stroke with round caps and joins.
  Path _mark(Size size) {
    final t = size.width * BrandGeometry.thickness;
    final left = size.width * (0.5 - BrandGeometry.halfWidth);
    final right = size.width * (0.5 + BrandGeometry.halfWidth);
    final top = size.height * BrandGeometry.top;
    final bottom = size.height * BrandGeometry.bottom;
    final points = [
      Offset(left, bottom),
      Offset(left, top),
      Offset(size.width / 2, size.height * BrandGeometry.vertex),
      Offset(right, top),
      Offset(right, bottom),
    ];

    var mark = _capsule(points[0], points[1], t);
    for (var i = 1; i < points.length - 1; i++) {
      mark = Path.combine(
        PathOperation.union,
        mark,
        _capsule(points[i], points[i + 1], t),
      );
    }
    return mark;
  }

  /// A stadium [thickness] wide whose centre line runs from [a] to [b].
  Path _capsule(Offset a, Offset b, double thickness) {
    final c = (a + b) / 2;
    final d = b - a;
    final rect = Rect.fromCenter(
      center: c,
      width: d.distance + thickness,
      height: thickness,
    );
    final bar = Path()
      ..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(thickness / 2)));
    return bar.transform(_rotationAbout(d.direction, c));
  }

  /// Column-major 4×4 rotation about [c]. Hand-rolled to keep this file free of
  /// a `vector_math` import for what is ultimately six numbers.
  static Float64List _rotationAbout(double angle, Offset c) {
    final cos = math.cos(angle), sin = math.sin(angle);
    final m = Float64List(16);
    m[0] = cos;
    m[1] = sin;
    m[4] = -sin;
    m[5] = cos;
    m[10] = 1;
    m[12] = c.dx - c.dx * cos + c.dy * sin;
    m[13] = c.dy - c.dx * sin - c.dy * cos;
    m[15] = 1;
    return m;
  }

  @override
  bool shouldRepaint(_MarkPainter old) =>
      old.tile != tile || old.ink != ink || old.rim != rim;
}

/// [AppInfo.name], set the way the brand sets it: heavy and tight.
class BrandWordmark extends StatelessWidget {
  const BrandWordmark({super.key, this.fontSize = 26, this.color});

  final double fontSize;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Text(
      AppInfo.name,
      style: TextStyle(
        fontSize: fontSize,
        fontWeight: FontWeight.w800,
        letterSpacing: fontSize * 0.06,
        height: 1.1,
        color: color ?? Theme.of(context).colorScheme.onSurface,
      ),
    );
  }
}

/// Mark and wordmark locked together, for headers and the About screen.
class BrandLockup extends StatelessWidget {
  const BrandLockup({super.key, this.markSize = 34, this.fontSize = 24});

  final double markSize;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        BrandMark(size: markSize),
        SizedBox(width: markSize * 0.34),
        BrandWordmark(fontSize: fontSize),
      ],
    );
  }
}
