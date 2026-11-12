import 'dart:math' as math;

import 'package:flutter/material.dart';

/// 앱 전체에서 쓰는 색.
class C {
  static const green = Color(0xFF58CC02);
  static const greenDark = Color(0xFF46A302);
  static const greenSoft = Color(0xFFD7FFB8);
  static const blue = Color(0xFF1CB0F6);
  static const blueDark = Color(0xFF1487C0);
  static const blueSoft = Color(0xFFDDF4FF);
  static const red = Color(0xFFFF4B4B);
  static const redDark = Color(0xFFD33131);
  static const redSoft = Color(0xFFFFDFE0);
  static const orange = Color(0xFFFF9600);
  static const orangeDark = Color(0xFFD97F00);
  static const yellow = Color(0xFFFFC800);
  static const yellowDark = Color(0xFFE0A800);
  static const purple = Color(0xFF9B6BFF);
  static const purpleDark = Color(0xFF7A4FE0);
  static const ink = Color(0xFF3C3C3C);
  static const sub = Color(0xFF8A8A8A);
  static const line = Color(0xFFE5E5E5);
  static const soft = Color(0xFFF7F7F7);
}

double clamp01(double v) => v < 0.0 ? 0.0 : (v > 1.0 ? 1.0 : v);

/// 아래쪽에 두꺼운 그림자가 있고 누르면 들어가는 버튼.
class ChunkyButton extends StatefulWidget {
  const ChunkyButton({
    super.key,
    required this.label,
    required this.onTap,
    this.color = C.green,
    this.shade = C.greenDark,
    this.textColor = Colors.white,
    this.border,
    this.icon,
    this.height = 54,
    this.expand = true,
    this.fontSize = 17,
  });

  final String label;
  final VoidCallback? onTap;
  final Color color;
  final Color shade;
  final Color textColor;
  final Color? border;
  final IconData? icon;
  final double height;
  final bool expand;
  final double fontSize;

  @override
  State<ChunkyButton> createState() => _ChunkyButtonState();
}

class _ChunkyButtonState extends State<ChunkyButton> {
  bool _down = false;

  void _set(bool v) {
    if (mounted) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    final face = enabled ? widget.color : C.line;
    final shade = enabled ? widget.shade : const Color(0xFFCFCFCF);
    final fg = enabled ? widget.textColor : const Color(0xFFAFAFAF);
    final offset = _down ? 4.0 : 0.0;
    final borderColor = widget.border;
    final body = Container(
      height: widget.height,
      margin: EdgeInsets.only(top: offset, bottom: 4.0 - offset),
      padding: const EdgeInsets.symmetric(horizontal: 18),
      decoration: BoxDecoration(
        color: face,
        borderRadius: BorderRadius.circular(16),
        border: borderColor == null || !enabled
            ? null
            : Border.all(color: borderColor, width: 2),
        boxShadow: [BoxShadow(color: shade, offset: Offset(0, 4.0 - offset))],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (widget.icon != null) ...[
            Icon(widget.icon, color: fg, size: widget.fontSize + 6),
            const SizedBox(width: 6),
          ],
          Flexible(
            child: Text(
              widget.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: fg,
                fontSize: widget.fontSize,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ],
      ),
    );
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: enabled ? (_) => _set(true) : null,
      onTapCancel: enabled ? () => _set(false) : null,
      onTapUp: enabled ? (_) => _set(false) : null,
      onTap: widget.onTap,
      child: widget.expand
          ? SizedBox(width: double.infinity, child: body)
          : IntrinsicWidth(child: body),
    );
  }
}

enum TileState { normal, selected, correct, wrong, disabled }

/// 보기·글자 타일.
class OptionTile extends StatelessWidget {
  const OptionTile({
    super.key,
    required this.text,
    required this.onTap,
    this.state = TileState.normal,
    this.dense = false,
    this.fontSize = 16,
  });

  final String text;
  final VoidCallback onTap;
  final TileState state;
  final bool dense;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    Color border = C.line;
    Color bg = Colors.white;
    Color fg = C.ink;
    if (state == TileState.selected) {
      border = C.blue;
      bg = C.blueSoft;
      fg = C.blueDark;
    } else if (state == TileState.correct) {
      border = C.green;
      bg = C.greenSoft;
      fg = C.greenDark;
    } else if (state == TileState.wrong) {
      border = C.red;
      bg = C.redSoft;
      fg = C.redDark;
    } else if (state == TileState.disabled) {
      bg = C.soft;
      fg = const Color(0xFFCDCDCD);
    }
    return GestureDetector(
      onTap: state == TileState.disabled ? null : onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        margin: const EdgeInsets.only(bottom: 3),
        padding: EdgeInsets.symmetric(
          horizontal: dense ? 14 : 16,
          vertical: dense ? 10 : 14,
        ),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: border, width: 2),
          boxShadow: [BoxShadow(color: border, offset: const Offset(0, 3))],
        ),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: fg,
            fontSize: fontSize,
            height: 1.35,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class Pill extends StatelessWidget {
  const Pill({
    super.key,
    required this.text,
    this.emoji,
    this.color = C.ink,
    this.bg = C.soft,
  });

  final String text;
  final String? emoji;
  final Color color;
  final Color bg;

  @override
  Widget build(BuildContext context) {
    final e = emoji;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (e != null) ...[
            Text(e, style: const TextStyle(fontSize: 14)),
            const SizedBox(width: 4),
          ],
          Text(
            text,
            style: TextStyle(
              color: color,
              fontSize: 13,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class RoundCard extends StatelessWidget {
  const RoundCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.color = Colors.white,
    this.border = C.line,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color color;
  final Color border;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final box = Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 3),
      padding: padding,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: border, width: 2),
        boxShadow: [BoxShadow(color: border, offset: const Offset(0, 3))],
      ),
      child: child,
    );
    if (onTap == null) return box;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: box,
    );
  }
}

/// 부드럽게 차오르는 진행 막대.
class GameBar extends StatelessWidget {
  const GameBar({
    super.key,
    required this.value,
    this.color = C.green,
    this.track = C.line,
    this.height = 16,
  });

  final double value;
  final Color color;
  final Color track;
  final double height;

  @override
  Widget build(BuildContext context) {
    final target = value.isNaN ? 0.0 : clamp01(value);
    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: Container(
        height: height,
        color: track,
        alignment: Alignment.centerLeft,
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 0.0, end: target),
          duration: const Duration(milliseconds: 600),
          curve: Curves.easeOutCubic,
          builder: (context, v, _) => FractionallySizedBox(
            widthFactor: clamp01(v),
            child: Container(
              height: height,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(height),
              ),
              child: Align(
                alignment: Alignment.topCenter,
                child: FractionallySizedBox(
                  widthFactor: 0.8,
                  child: Container(
                    height: height * 0.28,
                    margin: EdgeInsets.only(top: height * 0.2),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(height),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 통통 튀며 나타나는 효과.
class PopIn extends StatelessWidget {
  const PopIn({super.key, required this.child, this.delayMs = 0});

  final Widget child;
  final int delayMs;

  @override
  Widget build(BuildContext context) {
    final total = 550 + delayMs;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.0, end: 1.0),
      duration: Duration(milliseconds: total),
      curve: Interval(delayMs / total, 1.0, curve: Curves.easeOutBack),
      builder: (context, v, c) =>
          Transform.scale(scale: v < 0.0 ? 0.0 : v, child: c),
      child: child,
    );
  }
}

/// 아래에서 올라오는 효과(정답/오답 패널).
class SlideUp extends StatelessWidget {
  const SlideUp({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
      builder: (context, v, c) => Transform.translate(
        offset: Offset(0, (1 - v) * 80),
        child: Opacity(opacity: clamp01(v), child: c),
      ),
      child: child,
    );
  }
}

/// 숫자가 올라가는 텍스트.
class CountUp extends StatelessWidget {
  const CountUp({
    super.key,
    required this.value,
    this.from = 0,
    this.style,
    this.prefix = '',
    this.suffix = '',
  });

  final int value;
  final int from;
  final TextStyle? style;
  final String prefix;
  final String suffix;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: from.toDouble(), end: value.toDouble()),
      duration: const Duration(milliseconds: 1100),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) =>
          Text('$prefix${v.round()}$suffix', style: style),
    );
  }
}

/// 이번 주 월~일 학습 체크.
class WeekStrip extends StatelessWidget {
  const WeekStrip({super.key, required this.checks, required this.today});

  final List<bool> checks;
  final int today;

  static const _names = ['월', '화', '수', '목', '금', '토', '일'];

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (var i = 0; i < 7; i++)
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _names[i],
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: i == today ? C.orange : C.sub,
                ),
              ),
              const SizedBox(height: 6),
              AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: checks[i] ? C.orange : C.line,
                  border: i == today && !checks[i]
                      ? Border.all(color: C.orange, width: 2)
                      : null,
                ),
                child: checks[i]
                    ? const Icon(Icons.check_rounded,
                        color: Colors.white, size: 22)
                    : null,
              ),
            ],
          ),
      ],
    );
  }
}

const _confettiColors = [C.green, C.blue, C.red, C.orange, C.yellow, C.purple];

class _Piece {
  _Piece(math.Random r)
      : x = r.nextDouble(),
        delay = r.nextDouble() * 0.35,
        speed = 0.7 + r.nextDouble() * 0.6,
        drift = 12 + r.nextDouble() * 28,
        spin = r.nextDouble() * 6.28,
        size = 6 + r.nextDouble() * 7,
        round = r.nextBool(),
        color = _confettiColors[r.nextInt(_confettiColors.length)];

  final double x;
  final double delay;
  final double speed;
  final double drift;
  final double spin;
  final double size;
  final bool round;
  final Color color;
}

/// 위에서 떨어지는 색종이. 한 번 재생된다.
class ConfettiBurst extends StatefulWidget {
  const ConfettiBurst({super.key, this.count = 70});

  final int count;

  @override
  State<ConfettiBurst> createState() => _ConfettiBurstState();
}

class _ConfettiBurstState extends State<ConfettiBurst>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  late final List<_Piece> _pieces;

  @override
  void initState() {
    super.initState();
    final r = math.Random();
    _pieces = List.generate(widget.count, (_) => _Piece(r));
    _c = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.of(context).disableAnimations) {
      return const SizedBox.shrink();
    }
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) => CustomPaint(
          size: Size.infinite,
          painter: _ConfettiPainter(_pieces, _c.value),
        ),
      ),
    );
  }
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.pieces, this.t);

  final List<_Piece> pieces;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    for (final p in pieces) {
      final v = clamp01((t - p.delay) / (1 - p.delay));
      if (v <= 0) continue;
      final y = -20 + v * p.speed * (size.height + 60);
      final x = p.x * size.width + math.sin(v * 7 + p.spin) * p.drift;
      paint.color = p.color.withValues(alpha: clamp01(1.4 - v * 1.4));
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(v * 8 + p.spin);
      if (p.round) {
        canvas.drawCircle(Offset.zero, p.size / 2, paint);
      } else {
        canvas.drawRect(
          Rect.fromCenter(
            center: Offset.zero,
            width: p.size,
            height: p.size * 0.6,
          ),
          paint,
        );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter oldDelegate) =>
      oldDelegate.t != t;
}
