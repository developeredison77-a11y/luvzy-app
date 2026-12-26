import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../shared/style/palette.dart';
import '../../../../../shared/widgets/auth_network_image.dart';

/// The searching animation of Random Call: a big centre photo that crossfades
/// through [photos] and up to 8 smaller photos drifting on faint orbit rings,
/// with soft glows and a few particles.
///
/// One repeating controller drives everything. The orbit avatars move through
/// a [Flow] (transform only, no rebuild or relayout) and the rings, glow and
/// particles are one painter, so a frame costs a handful of draw calls.
/// Nothing ticks when [animate] is false or the system asks for reduced
/// motion; the widget then shows a still frame.
class RandomMatchOrbit extends StatefulWidget {
  const RandomMatchOrbit({
    required this.photos,
    required this.animate,
    this.size,
    super.key,
  });

  /// Photo URLs of eligible hosts. May be empty (a placeholder is shown).
  final List<String> photos;

  /// False pauses every animation (page in the background, tests).
  final bool animate;

  /// Side of the square. Null fills the shorter side of the constraints.
  final double? size;

  @override
  State<RandomMatchOrbit> createState() => _RandomMatchOrbitState();
}

/// How many centre photos one controller loop shows; the loop is
/// `_photosPerLoop * 1.6 s`, so the cycle wraps without a jump.
const _photosPerLoop = 9;
const _loop = Duration(milliseconds: 14400);

/// A still frame when nothing animates (angles look balanced, not stacked).
const _stillValue = 0.12;

class _RandomMatchOrbitState extends State<RandomMatchOrbit>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  /// One painter for the whole life of the widget (it repaints on the
  /// controller and rebuilds its shaders only when the size changes).
  late final _OrbitPainter _painter;
  int _centreIndex = 0;
  bool _reduceMotion = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: _loop)
      ..value = _stillValue
      ..addListener(_onTick);
    _painter = _OrbitPainter(_controller);
  }

  /// Rebuilds only when the centre photo changes (every 1.6 s).
  void _onTick() {
    final index = (_controller.value * _photosPerLoop).floor();
    if (index != _centreIndex && mounted) setState(() => _centreIndex = index);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    _syncRunning();
  }

  @override
  void didUpdateWidget(RandomMatchOrbit oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncRunning();
  }

  void _syncRunning() {
    final run = widget.animate && !_reduceMotion;
    if (run && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!run && _controller.isAnimating) {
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
    final fixed = widget.size;
    final child = fixed != null
        ? SizedBox.square(dimension: fixed, child: _body(fixed))
        : LayoutBuilder(
            builder: (context, box) {
              final side = math.min(
                box.maxWidth.isFinite ? box.maxWidth : 320.0,
                box.maxHeight.isFinite ? box.maxHeight : 320.0,
              );
              return Center(
                child: SizedBox.square(dimension: side, child: _body(side)),
              );
            },
          );
    // No TickerMode here: the controller is stopped by [_syncRunning], and a
    // muted subtree would also stop the photos listening, so a photo failing
    // while paused would be reported as an unhandled image error.
    return ExcludeSemantics(child: child);
  }

  Widget _body(double side) {
    final photos = widget.photos;
    final count = math.min(_maxOrbit, photos.length);
    // The nearest (most opaque) slots are used first when photos are few.
    final slots = _slots.sublist(_slots.length - count);
    final centre = side * _centreFraction;
    return Stack(
      alignment: Alignment.center,
      children: [
        Positioned.fill(
          child: RepaintBoundary(child: CustomPaint(painter: _painter)),
        ),
        if (count > 0)
          Positioned.fill(
            child: Flow(
              delegate: _OrbitFlow(_controller, slots, side),
              clipBehavior: Clip.none,
              children: [
                for (var i = 0; i < count; i++)
                  RepaintBoundary(
                    child: _OrbitAvatar(
                      url: photos[(i * 3 + 1) % photos.length],
                      diameter: side * slots[i].diameter,
                    ),
                  ),
              ],
            ),
          ),
        RepaintBoundary(
          child: SizedBox.square(
            dimension: centre,
            child: AnimatedSwitcher(
              duration: _reduceMotion
                  ? Duration.zero
                  : const Duration(milliseconds: 700),
              child: photos.isEmpty
                  ? const _Placeholder(key: ValueKey('placeholder'))
                  : _Photo(
                      key: ValueKey(_centreIndex % photos.length),
                      url: photos[_centreIndex % photos.length],
                      diameter: centre,
                    ),
            ),
          ),
        ),
      ],
    );
  }
}

const _maxOrbit = 8;

/// The centre photo's share of the side.
const _centreFraction = 0.34;

/// One orbit position: [ring] and [diameter] are fractions of the half side
/// and the side; [opacity] fakes depth (far photos are dim and small).
class _Slot {
  const _Slot(this.ring, this.angle, this.diameter, this.opacity, this.dir);
  final double ring;
  final double angle;
  final double diameter;
  final double opacity;
  final int dir;
}

/// Ordered far to near so nearer photos paint over farther ones.
const _slots = <_Slot>[
  _Slot(0.90, 5.5, 0.070, 0.30, 1),
  _Slot(0.90, 0.3, 0.075, 0.35, 1),
  _Slot(0.90, 2.6, 0.085, 0.50, 1),
  _Slot(0.72, 4.4, 0.090, 0.55, -1),
  _Slot(0.72, 3.0, 0.100, 0.70, -1),
  _Slot(0.72, 1.4, 0.115, 0.80, -1),
  _Slot(0.50, 0.0, 0.100, 0.85, 1),
  _Slot(0.50, 3.3, 0.120, 0.95, 1),
];

/// Ring radii (fractions of the half side) drawn faintly behind the avatars.
const _ringRadii = <double>[0.50, 0.72, 0.90];

class _OrbitFlow extends FlowDelegate {
  _OrbitFlow(this.controller, this.slots, this.side)
    : super(repaint: controller);

  final Animation<double> controller;
  final List<_Slot> slots;
  final double side;

  @override
  BoxConstraints getConstraintsForChild(int i, BoxConstraints constraints) =>
      BoxConstraints.tight(Size.square(side * slots[i].diameter));

  @override
  void paintChildren(FlowPaintingContext context) {
    final half = side / 2;
    final t = controller.value * 2 * math.pi;
    for (var i = 0; i < slots.length; i++) {
      final s = slots[i];
      final d = side * s.diameter;
      final a = s.angle + s.dir * t;
      final r = s.ring * half;
      context.paintChild(
        i,
        opacity: s.opacity,
        transform: Matrix4.translationValues(
          half + r * math.cos(a) - d / 2,
          half + r * math.sin(a) - d / 2,
          0,
        ),
      );
    }
  }

  @override
  bool shouldRepaint(_OrbitFlow old) =>
      old.side != side || old.slots.length != slots.length;
}

class _OrbitAvatar extends StatelessWidget {
  const _OrbitAvatar({required this.url, required this.diameter});

  final String url;
  final double diameter;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: Palette.white.withAlpha(46)),
        boxShadow: [
          BoxShadow(color: Palette.violet.withAlpha(70), blurRadius: 10),
        ],
      ),
      child: ClipOval(
        child: AuthNetworkImage(
          url: url,
          decodeSize: Size.square(diameter),
          fallback: const _Silhouette(),
        ),
      ),
    );
  }
}

/// The big centre photo with its soft glowing ring.
class _Photo extends StatelessWidget {
  const _Photo({required this.url, required this.diameter, super.key});

  final String url;
  final double diameter;

  @override
  Widget build(BuildContext context) {
    return ClipOval(
      child: AuthNetworkImage(
        url: url,
        decodeSize: Size.square(diameter),
        fallback: const _Silhouette(),
      ),
    );
  }
}

class _Silhouette extends StatelessWidget {
  const _Silhouette();

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Palette.surface3, Palette.surface2],
        ),
      ),
      child: Center(
        child: FractionallySizedBox(
          widthFactor: 0.55,
          heightFactor: 0.55,
          child: FittedBox(
            child: Icon(Icons.person_rounded, color: Color(0x55C4A9FF)),
          ),
        ),
      ),
    );
  }
}

/// Shown instead of the centre photo while no host photo is known.
class _Placeholder extends StatelessWidget {
  const _Placeholder({super.key});

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Palette.purple, Palette.violet, Palette.pink],
        ),
      ),
      child: Center(
        child: FractionallySizedBox(
          widthFactor: 0.5,
          heightFactor: 0.5,
          child: FittedBox(
            child: Icon(Icons.favorite_rounded, color: Color(0xCCFFFFFF)),
          ),
        ),
      ),
    );
  }
}

class _Particle {
  const _Particle(
    this.angle,
    this.radius,
    this.speed,
    this.size,
    this.phase,
    this.heart,
  );
  final double angle;
  final double radius;
  final int speed;
  final double size;
  final double phase;
  final bool heart;
}

/// Orbit rings, the glow and the ring around the centre photo, drifting
/// particles and tiny hearts. Paints are allocated once; shaders are rebuilt
/// only when the size changes. No blur filter is used.
class _OrbitPainter extends CustomPainter {
  _OrbitPainter(Animation<double> t) : _t = t, super(repaint: t) {
    final rnd = math.Random(7);
    _particles = List.generate(
      _particleCount,
      (i) => _Particle(
        rnd.nextDouble() * 2 * math.pi,
        0.2 + rnd.nextDouble() * 0.78,
        const [1, -1, 2][rnd.nextInt(3)],
        0.8 + rnd.nextDouble() * 1.6,
        rnd.nextDouble() * 2 * math.pi,
        i % 4 == 0,
      ),
    );
    _heart = Path()
      ..moveTo(0, 0.9)
      ..cubicTo(-1.6, -0.2, -0.9, -1.3, 0, -0.5)
      ..cubicTo(0.9, -1.3, 1.6, -0.2, 0, 0.9)
      ..close();
  }

  static const _particleCount = 24;
  final Animation<double> _t;
  late final List<_Particle> _particles;
  late final Path _heart;

  final Paint _ring = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1
    ..color = const Color(0x1FC4A9FF);
  final Paint _fill = Paint();
  final Paint _glow = Paint();
  final Paint _arc = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeWidth = 3;
  final Paint _halo = Paint();
  final Paint _edge = Paint()..style = PaintingStyle.stroke;

  Size? _shaderSize;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final half = size.shortestSide / 2;
    final rim = half * _centreFraction + 5; // just outside the centre photo
    final phase = _t.value * 2 * math.pi;

    // Shaders depend only on the size: built once per size, not per frame.
    final arcRect = Rect.fromCircle(center: c, radius: rim + 4);
    if (_shaderSize != size) {
      _shaderSize = size;
      _glow.shader = const RadialGradient(
        colors: [Color(0x667C3AED), Color(0x22A855F7), Color(0x00090B18)],
        stops: [0.0, 0.45, 1.0],
      ).createShader(Rect.fromCircle(center: c, radius: half));
      _halo.shader = const RadialGradient(
        colors: [Color(0x78EA68C9), Color(0x00EA68C9)],
        stops: [0.72, 1.0],
      ).createShader(Rect.fromCircle(center: c, radius: rim * 1.35));
      _arc.shader = const SweepGradient(
        colors: [Color(0x00EA68C9), Color(0xFFEA68C9)],
        endAngle: math.pi * 1.1,
      ).createShader(arcRect);
    }
    // Haze behind everything, brighter near the centre.
    canvas.drawCircle(c, half, _glow);

    for (final r in _ringRadii) {
      canvas.drawCircle(c, r * half, _ring);
    }

    // Halo and soft white-pink ring around the centre photo.
    canvas.drawCircle(c, rim * 1.35, _halo);

    _edge
      ..strokeWidth = 2
      ..color = Palette.white.withAlpha(150);
    canvas.drawCircle(c, rim, _edge);
    _edge
      ..strokeWidth = 5
      ..color = Palette.pink.withAlpha(36);
    canvas.drawCircle(c, rim, _edge);

    // A partial magenta arc sweeping round the photo.
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(phase * 2);
    canvas.translate(-c.dx, -c.dy);
    canvas.drawArc(arcRect, 0, math.pi * 1.1, false, _arc);
    canvas.restore();

    // Particles and hearts.
    for (final p in _particles) {
      final a = p.angle + p.speed * phase;
      final o = c + Offset(math.cos(a), math.sin(a)) * (p.radius * half);
      final twinkle = 0.35 + 0.65 * (0.5 + 0.5 * math.sin(phase * 3 + p.phase));
      if (p.heart) {
        _fill.color = Palette.pink.withAlpha((150 * twinkle).round());
        canvas.save();
        canvas.translate(o.dx, o.dy);
        canvas.scale(p.size * 2.2);
        canvas.drawPath(_heart, _fill);
        canvas.restore();
      } else {
        _fill.color = Palette.white.withAlpha((170 * twinkle).round());
        canvas.drawCircle(o, p.size * 0.7, _fill);
      }
    }
  }

  @override
  bool shouldRepaint(_OrbitPainter old) => old._t != _t;
}
