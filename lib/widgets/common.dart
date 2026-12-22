import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../l10n.dart';

const Color kProteinColor = Color(0xFFE57373);
const Color kCarbsColor = Color(0xFFFFB74D);
const Color kFatColor = Color(0xFF64B5F6);

String fmt0(num v) => v.round().toString();

String fmt1(num v) {
  final s = v.toStringAsFixed(1);
  return s.endsWith('.0') ? s.substring(0, s.length - 2) : s;
}

/// Circular calorie progress ring.
class CalorieRing extends StatelessWidget {
  final double eaten;
  final int goal;
  const CalorieRing({super.key, required this.eaten, required this.goal});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final remaining = goal - eaten;
    final over = remaining < 0;
    final progress = goal <= 0 ? 0.0 : (eaten / goal).clamp(0.0, 1.0);
    return SizedBox(
      width: 170,
      height: 170,
      child: CustomPaint(
        painter: _RingPainter(
          progress: progress,
          color: over ? cs.error : cs.primary,
          track: cs.surfaceContainerHighest,
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(fmt0(remaining.abs()),
                  style: Theme.of(context)
                      .textTheme
                      .headlineLarge
                      ?.copyWith(fontWeight: FontWeight.bold, color: over ? cs.error : null)),
              Text('${context.t(over ? 'over' : 'remaining')} (${context.t('kcal')})',
                  style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double progress;
  final Color color, track;
  _RingPainter({required this.progress, required this.color, required this.track});

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 16.0;
    final rect = Offset.zero & size;
    final r = rect.deflate(stroke / 2);
    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = track;
    canvas.drawArc(r, 0, math.pi * 2, false, base);
    if (progress > 0) {
      canvas.drawArc(r, -math.pi / 2, math.pi * 2 * progress, false,
          base..color = color);
    }
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) =>
      old.progress != progress || old.color != color || old.track != track;
}

/// Horizontal macro progress bar.
class MacroBar extends StatelessWidget {
  final String label;
  final double value, goal;
  final Color color;
  const MacroBar(
      {super.key,
      required this.label,
      required this.value,
      required this.goal,
      required this.color});

  @override
  Widget build(BuildContext context) {
    final p = goal <= 0 ? 0.0 : (value / goal).clamp(0.0, 1.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.labelMedium),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(
            value: p,
            minHeight: 8,
            color: color,
            backgroundColor: color.withValues(alpha: 0.18),
          ),
        ),
        const SizedBox(height: 4),
        Text('${fmt0(value)} / ${fmt0(goal)} g',
            style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}

class StatTile extends StatelessWidget {
  final String label, value;
  final IconData? icon;
  const StatTile({super.key, required this.label, required this.value, this.icon});

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Column(
      children: [
        if (icon != null) Icon(icon, size: 20, color: Theme.of(context).colorScheme.primary),
        Text(value, style: tt.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
        Text(label, style: tt.bodySmall, textAlign: TextAlign.center),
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
        padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
        child: Row(
          children: [
            Expanded(
              child: Text(text,
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w600)),
            ),
            ?trailing,
          ],
        ),
      );
}

void showSnack(BuildContext context, String msg, {bool error = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: error ? Theme.of(context).colorScheme.error : null,
    ));
}

double? parseNum(String s) => double.tryParse(s.trim().replaceAll(',', '.'));
