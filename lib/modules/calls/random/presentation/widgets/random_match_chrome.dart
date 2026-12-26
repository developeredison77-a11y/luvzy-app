import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_header_base.dart';
import '../../../../wallet/wallet/presentation/format/coin_formats.dart';

const _violetDeep = Color(0xFF12062B);
const _violetNight = Color(0xFF0A0420);
const _magenta = Color(0xFFE040FB);
const _orchid = Color(0xFF9B30FF);

/// The Random Call backdrop: a deep violet gradient with two soft magenta
/// waves along the bottom. Static; painted once.
class RandomMatchBackdrop extends StatelessWidget {
  const RandomMatchBackdrop({super.key});

  @override
  Widget build(BuildContext context) => const RepaintBoundary(
    child: SizedBox.expand(child: CustomPaint(painter: _BackdropPainter())),
  );
}

class _BackdropPainter extends CustomPainter {
  const _BackdropPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_violetDeep, _violetNight, Color(0xFF14062E)],
          stops: [0, .55, 1],
        ).createShader(rect),
    );
    // A faint glow behind the orbit.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0, -.1),
          radius: .9,
          colors: [_orchid.withValues(alpha: .20), const Color(0x00000000)],
        ).createShader(rect),
    );
    _wave(canvas, size, top: .90, lift: .05, alpha: .38, flip: false);
    _wave(canvas, size, top: .94, lift: .035, alpha: .70, flip: true);
  }

  void _wave(
    Canvas canvas,
    Size size, {
    required double top,
    required double lift,
    required double alpha,
    required bool flip,
  }) {
    final y = size.height * top;
    final h = size.height * lift;
    final path = Path()..moveTo(0, y + (flip ? 0 : h));
    path.cubicTo(
      size.width * .30,
      y + (flip ? -h : h * 2),
      size.width * .55,
      y + (flip ? h * 2 : -h),
      size.width,
      y + (flip ? 0 : h * .4),
    );
    path
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    final bounds = Rect.fromLTWH(0, y - h, size.width, size.height - y + h);
    canvas.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          colors: [
            _magenta.withValues(alpha: alpha),
            _orchid.withValues(alpha: alpha),
          ],
        ).createShader(bounds),
    );
  }

  @override
  bool shouldRepaint(_BackdropPainter oldDelegate) => false;
}

/// Wordmark on the start side, the coin pill on the end side.
class RandomMatchHeader extends StatelessWidget {
  const RandomMatchHeader({
    required this.balance,
    required this.onAddCoins,
    super.key,
  });

  final int? balance;
  final VoidCallback onAddCoins;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.fromSTEB(20, 8, 16, 0),
    child: Row(
      children: [
        const LuvzyWordmark(width: 110, height: 32),
        const Spacer(),
        _CoinPill(balance: balance, onAdd: onAddCoins),
      ],
    ),
  );
}

class _CoinPill extends StatelessWidget {
  const _CoinPill({required this.balance, required this.onAdd});

  final int? balance;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final value = balance;
    final text = value == null ? '—' : formatCoins(l10n.localeName, value);
    return Container(
      key: const ValueKey('random-coin-pill'),
      padding: const EdgeInsetsDirectional.fromSTEB(12, 3, 4, 3),
      decoration: BoxDecoration(
        color: const Color(0x66120A2E),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: const Color(0x66A855F7)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            container: true,
            label: l10n.randomMatchBalance(text),
            child: ExcludeSemantics(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.monetization_on_rounded,
                    color: Palette.gold,
                    size: 22,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    text,
                    style: Styles.quicksand16Bold.copyWith(
                      color: Palette.white,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 6),
          Semantics(
            button: true,
            label: l10n.randomMatchAddCoins,
            child: ExcludeSemantics(
              child: InkResponse(
                onTap: onAdd,
                radius: 24,
                child: const SizedBox.square(
                  dimension: 40,
                  child: Center(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          colors: [_orchid, Palette.purple],
                        ),
                      ),
                      child: SizedBox.square(
                        dimension: 28,
                        child: Icon(
                          Icons.add_rounded,
                          color: Palette.white,
                          size: 20,
                        ),
                      ),
                    ),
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

/// "Finding someone special..." with the accent in a pink gradient.
class RandomMatchTitle extends StatelessWidget {
  const RandomMatchTitle({required this.lead, this.accent, super.key});

  final String lead;
  final String? accent;

  @override
  Widget build(BuildContext context) {
    final style = Styles.quicksand25.copyWith(
      color: Palette.white,
      fontWeight: FontWeight.w700,
      height: 1.2,
    );
    final accent = this.accent;
    return Semantics(
      header: true,
      label: accent == null ? lead : '$lead $accent',
      child: ExcludeSemantics(
        child: Wrap(
          alignment: WrapAlignment.center,
          spacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(lead, style: style),
            if (accent != null)
              ShaderMask(
                blendMode: BlendMode.srcIn,
                shaderCallback: (rect) => const LinearGradient(
                  colors: [Color(0xFFFF6BD6), _magenta],
                ).createShader(rect),
                child: Text(accent, style: style),
              ),
          ],
        ),
      ),
    );
  }
}

/// Thin lines on both sides of a dice icon and the label.
class RandomMatchLabel extends StatelessWidget {
  const RandomMatchLabel({super.key});

  @override
  Widget build(BuildContext context) {
    const line = Expanded(
      child: Divider(height: 1, thickness: 1, color: Color(0x4D9B5CFF)),
    );
    return Row(
      children: [
        const SizedBox(width: 12),
        line,
        const SizedBox(width: 12),
        const Icon(LucideIcons.dices, size: 22, color: Color(0xFFEBDDFF)),
        const SizedBox(width: 8),
        Text(
          appText.randomMatchLabel,
          style: Styles.quicksand16SemiBold.copyWith(color: Palette.white),
        ),
        const SizedBox(width: 12),
        line,
        const SizedBox(width: 12),
      ],
    );
  }
}

/// Four soft bars that rise and fall, next to "Searching for online users".
class RandomMatchEqualizer extends StatefulWidget {
  const RandomMatchEqualizer({required this.animate, super.key});

  final bool animate;

  @override
  State<RandomMatchEqualizer> createState() => _RandomMatchEqualizerState();
}

class _RandomMatchEqualizerState extends State<RandomMatchEqualizer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
    value: .3,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(RandomMatchEqualizer oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    final run = widget.animate && !MediaQuery.disableAnimationsOf(context);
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
  Widget build(BuildContext context) => ExcludeSemantics(
    child: RepaintBoundary(
      child: CustomPaint(
        size: const Size(22, 22),
        painter: _EqualizerPainter(_controller),
      ),
    ),
  );
}

class _EqualizerPainter extends CustomPainter {
  _EqualizerPainter(this._animation) : super(repaint: _animation);

  final Animation<double> _animation;
  static final _paint = Paint()
    ..strokeCap = StrokeCap.round
    ..strokeWidth = 3
    ..color = _magenta;
  static const _phases = [0.0, .35, .7, .15];

  @override
  void paint(Canvas canvas, Size size) {
    final gap = size.width / _phases.length;
    for (var i = 0; i < _phases.length; i++) {
      final wave = math.sin((_animation.value + _phases[i]) * 2 * math.pi);
      final h = size.height * (.35 + .6 * (wave * .5 + .5));
      final x = gap * (i + .5);
      canvas.drawLine(
        Offset(x, (size.height - h) / 2),
        Offset(x, (size.height + h) / 2),
        _paint,
      );
    }
  }

  @override
  bool shouldRepaint(_EqualizerPainter oldDelegate) => false;
}

/// Pill with a violet to pink gradient border and a dark fill.
class RandomMatchOutlineButton extends StatelessWidget {
  const RandomMatchOutlineButton({
    required this.label,
    required this.onPressed,
    this.icon = Icons.close_rounded,
    super.key,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    enabled: onPressed != null,
    label: label,
    excludeSemantics: true,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 300, minHeight: 52),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          gradient: const LinearGradient(colors: [_orchid, _magenta]),
          boxShadow: const [
            BoxShadow(color: Color(0x339B30FF), blurRadius: 14),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(1.5),
          child: Material(
            color: const Color(0xFF0E0524),
            borderRadius: BorderRadius.circular(999),
            child: InkWell(
              borderRadius: BorderRadius.circular(999),
              onTap: onPressed,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 28,
                  vertical: 12,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(icon, size: 20, color: Palette.white),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        label,
                        style: Styles.quicksand16SemiBold.copyWith(
                          color: Palette.white,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
