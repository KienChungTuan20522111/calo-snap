import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../l10n.dart';

const Color kProteinColor = Color(0xFFF43F5E); // Coral Rose
const Color kCarbsColor = Color(0xFFF59E0B); // Warm Amber
const Color kFatColor = Color(0xFF0EA5E9); // Sky Blue
const Color kAiViolet = Color(0xFF7C3AED); // AI Violet
const Color kAiIndigo = Color(0xFF4F46E5); // AI Indigo

const LinearGradient kHeroGradientLight = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFF059669), Color(0xFF10B981), Color(0xFF0D9488)],
);

const LinearGradient kHeroGradientDark = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFF064E3B), Color(0xFF047857), Color(0xFF0F766E)],
);

const LinearGradient kAiGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [kAiIndigo, kAiViolet, Color(0xFF9333EA)],
);

LinearGradient heroGradient(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
        ? kHeroGradientDark
        : kHeroGradientLight;

String fmt0(num v) => v.round().toString();

String fmt1(num v) {
  final s = v.toStringAsFixed(1);
  return s.endsWith('.0') ? s.substring(0, s.length - 2) : s;
}

/// Rounded colored icon container used across modern cards & lists.
class IconBadge extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double size;

  const IconBadge({
    super.key,
    required this.icon,
    required this.color,
    this.size = 42,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(size * 0.34),
      ),
      child: Icon(icon, color: color, size: size * 0.52),
    );
  }
}

/// Animated circular calorie progress ring designed for the Hero card.
class CalorieRing extends StatelessWidget {
  final double eaten;
  final int goal;
  final bool onHero;

  const CalorieRing({
    super.key,
    required this.eaten,
    required this.goal,
    this.onHero = false,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final remaining = goal - eaten;
    final over = remaining < 0;
    final targetProgress = goal <= 0 ? 0.0 : (eaten / goal).clamp(0.0, 1.0);

    final fgColor = onHero
        ? (over ? const Color(0xFFFDA4AF) : Colors.white)
        : (over ? cs.error : cs.primary);
    final trackColor = onHero
        ? Colors.white.withValues(alpha: 0.2)
        : cs.surfaceContainerHighest;
    final subColor =
        onHero ? Colors.white.withValues(alpha: 0.85) : cs.onSurfaceVariant;

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: targetProgress),
      duration: const Duration(milliseconds: 650),
      curve: Curves.easeOutCubic,
      builder: (context, progress, _) => SizedBox(
        width: 158,
        height: 158,
        child: CustomPaint(
          painter: _RingPainter(
            progress: progress,
            color: fgColor,
            track: trackColor,
            glow: onHero,
          ),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  over
                      ? Icons.warning_amber_rounded
                      : Icons.local_fire_department_rounded,
                  size: 20,
                  color: over
                      ? (onHero ? const Color(0xFFFECDD3) : cs.error)
                      : (onHero ? const Color(0xFFFDE68A) : cs.primary),
                ),
                const SizedBox(height: 2),
                Text(
                  fmt0(remaining.abs()),
                  style: TextStyle(
                    fontSize: 32,
                    height: 1.05,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -1,
                    color: fgColor,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${context.t(over ? 'over' : 'remaining')} (${context.t('kcal')})',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: subColor,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double progress;
  final Color color, track;
  final bool glow;
  _RingPainter({
    required this.progress,
    required this.color,
    required this.track,
    this.glow = false,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 14.0;
    final rect = Offset.zero & size;
    final r = rect.deflate(stroke / 2 + 2);
    final trackPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = track;
    canvas.drawArc(r, 0, math.pi * 2, false, trackPaint);

    if (progress > 0) {
      if (glow) {
        final glowPaint = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke + 4
          ..strokeCap = StrokeCap.round
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6)
          ..color = color.withValues(alpha: 0.35);
        canvas.drawArc(r, -math.pi / 2, math.pi * 2 * progress, false, glowPaint);
      }
      final arcPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..color = color;
      canvas.drawArc(r, -math.pi / 2, math.pi * 2 * progress, false, arcPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) =>
      old.progress != progress || old.color != color || old.track != track;
}

/// Modern macro mini-card with icon pill and animated progress bar.
class MacroBar extends StatelessWidget {
  final String label;
  final double value, goal;
  final Color color;
  final IconData icon;

  const MacroBar({
    super.key,
    required this.label,
    required this.value,
    required this.goal,
    required this.color,
    this.icon = Icons.bolt_rounded,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final p = goal <= 0 ? 0.0 : (value / goal).clamp(0.0, 1.0);
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 15, color: color),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: cs.onSurface,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: p),
            duration: const Duration(milliseconds: 500),
            curve: Curves.easeOutCubic,
            builder: (_, val, _) => ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: val,
                minHeight: 7,
                color: color,
                backgroundColor: color.withValues(alpha: 0.18),
              ),
            ),
          ),
          const SizedBox(height: 6),
          RichText(
            text: TextSpan(
              style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
              children: [
                TextSpan(
                  text: fmt0(value),
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: cs.onSurface,
                  ),
                ),
                TextSpan(text: ' / ${fmt0(goal)}g'),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class StatTile extends StatelessWidget {
  final String label, value;
  final IconData? icon;
  final Color? color;

  const StatTile({
    super.key,
    required this.label,
    required this.value,
    this.icon,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final c = color ?? cs.primary;
    final tt = Theme.of(context).textTheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: c.withValues(alpha: 0.14),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 17, color: c),
          ),
          const SizedBox(height: 6),
        ],
        Text(
          value,
          style: tt.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

class SectionTitle extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const SectionTitle(this.text, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
        child: Row(
          children: [
            Expanded(
              child: Text(
                text,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.2,
                    ),
              ),
            ),
            ?trailing,
          ],
        ),
      );
}

/// Small colored pill tag for macros or status badges.
class MacroPill extends StatelessWidget {
  final String text;
  final Color color;

  const MacroPill({super.key, required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

void showSnack(BuildContext context, String msg, {bool error = false}) {
  final cs = Theme.of(context).colorScheme;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        content: Text(msg),
        backgroundColor: error ? cs.error : null,
      ),
    );
}

double? parseNum(String s) => double.tryParse(s.trim().replaceAll(',', '.'));
