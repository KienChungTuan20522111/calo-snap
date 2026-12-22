import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../db.dart';
import '../l10n.dart';
import '../models.dart';
import '../state.dart';
import '../utils/nutrition.dart';
import '../widgets/common.dart';

enum WeightRange { m1, m3, m6, y1, all }

class WeightScreen extends StatefulWidget {
  const WeightScreen({super.key});

  @override
  State<WeightScreen> createState() => _WeightScreenState();
}

class _WeightScreenState extends State<WeightScreen> {
  List<WeightLog> _all = [];
  WeightRange _range = WeightRange.m3;
  int _loadedRevision = -1;

  Future<void> _load() async {
    final list = await AppDatabase.instance.weights();
    if (mounted) setState(() => _all = list);
  }

  List<WeightLog> get _visible {
    if (_range == WeightRange.all) return _all;
    final days = switch (_range) {
      WeightRange.m1 => 30,
      WeightRange.m3 => 90,
      WeightRange.m6 => 182,
      WeightRange.y1 => 365,
      WeightRange.all => 0,
    };
    final from = dayKey(DateTime.now().subtract(Duration(days: days)));
    return _all.where((w) => w.date.compareTo(from) >= 0).toList();
  }

  Future<void> _edit([WeightLog? existing]) async {
    final state = context.read<AppState>();
    DateTime date = existing != null ? parseDay(existing.date) : DateTime.now();
    final ctrl = TextEditingController(
      text: existing != null
          ? fmt1(existing.weightKg)
          : fmt1(state.currentWeight),
    );
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: Text(
            ctx.t('logWeight'),
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: ctrl,
                autofocus: true,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: ctx.t('weightKg'),
                  suffixText: 'kg',
                  prefixIcon: const Icon(Icons.monitor_weight_rounded),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final p = await showDatePicker(
                      context: ctx,
                      initialDate: date,
                      firstDate: DateTime(2015),
                      lastDate: DateTime.now(),
                    );
                    if (p != null) setD(() => date = p);
                  },
                  icon: const Icon(Icons.calendar_today_rounded, size: 18),
                  label: Text(DateFormat.yMMMd(state.languageCode).format(date)),
                ),
              ),
            ],
          ),
          actions: [
            if (existing != null)
              TextButton(
                onPressed: () async {
                  await AppDatabase.instance.deleteWeight(existing);
                  if (ctx.mounted) Navigator.pop(ctx, true);
                },
                child: Text(
                  ctx.t('delete'),
                  style: TextStyle(color: Theme.of(ctx).colorScheme.error),
                ),
              ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(ctx.t('cancel')),
            ),
            FilledButton(
              onPressed: () async {
                final v = parseNum(ctrl.text);
                if (v == null || v < 20 || v > 400) return;
                final now = DateTime.now().millisecondsSinceEpoch;
                final key = dayKey(date);
                final sameDay = await AppDatabase.instance.weightForDay(key);
                if (existing != null && existing.date != key) {
                  await AppDatabase.instance.deleteWeight(existing);
                }
                final target =
                    sameDay ?? (existing?.date == key ? existing : null);
                await AppDatabase.instance.upsertWeight(
                  WeightLog(
                    id: target?.id ?? const Uuid().v4(),
                    date: key,
                    weightKg: v,
                    updatedAt: now,
                  ),
                );
                if (ctx.mounted) Navigator.pop(ctx, true);
              },
              child: Text(ctx.t('saveShort')),
            ),
          ],
        ),
      ),
    );
    if (result == true) await state.dataChanged();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    if (state.revision != _loadedRevision) {
      _loadedRevision = state.revision;
      WidgetsBinding.instance.addPostFrameCallback((_) => _load());
    }
    final profile = state.profile!;
    final current = state.currentWeight;
    final start = _all.isNotEmpty ? _all.first.weightKg : profile.startWeightKg;
    final target = profile.targetWeightKg;
    final b = bmi(current, profile.heightCm);
    final toGo = (current - target).abs();
    final reached = profile.goal == Goal.lose
        ? current <= target
        : profile.goal == Goal.gain
            ? current >= target
            : toGo < 0.5;
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: Text(context.t('navWeight'))),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(),
        icon: const Icon(Icons.add_rounded),
        label: Text(
          context.t('logWeight'),
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
        children: [
          // Gradient Weight Hero Card
          Container(
            decoration: BoxDecoration(
              gradient: heroGradient(context),
              borderRadius: BorderRadius.circular(28),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF10B981).withValues(alpha: 0.22),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _heroStat(context.t('startWeight'), '${fmt1(start)} kg'),
                    Column(
                      children: [
                        Text(
                          '${fmt1(current)} kg',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 34,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -1,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 3),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            '${context.t('bmi')} ${fmt1(b)} • ${context.t(bmiCategoryKey(b))}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    _heroStat(context.t('targetWeight'), '${fmt1(target)} kg'),
                  ],
                ),
                const SizedBox(height: 16),
                _progressBar(start, current, target),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '${context.t('change')}: ${current - start > 0 ? '+' : ''}${fmt1(current - start)} kg',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.9),
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      reached
                          ? '🎉 ${context.t('reached')}'
                          : '${context.t('toGo')}: ${fmt1(toGo)} kg',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          SegmentedButton<WeightRange>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(
                  value: WeightRange.m1, label: Text(context.t('range1M'))),
              ButtonSegment(
                  value: WeightRange.m3, label: Text(context.t('range3M'))),
              ButtonSegment(
                  value: WeightRange.m6, label: Text(context.t('range6M'))),
              ButtonSegment(
                  value: WeightRange.y1, label: Text(context.t('range1Y'))),
              ButtonSegment(
                  value: WeightRange.all, label: Text(context.t('rangeAll'))),
            ],
            selected: {_range},
            onSelectionChanged: (s) => setState(() => _range = s.first),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 20, 20, 12),
              child: SizedBox(
                height: 240,
                child: _visible.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text(
                            context.t('noWeight'),
                            textAlign: TextAlign.center,
                            style: TextStyle(color: cs.onSurfaceVariant),
                          ),
                        ),
                      )
                    : WeightChart(
                        logs: _visible,
                        target: target,
                        lang: state.languageCode,
                      ),
              ),
            ),
          ),
          SectionTitle(context.t('history')),
          if (_all.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Center(
                child: Text(
                  context.t('noWeight'),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: cs.onSurfaceVariant),
                ),
              ),
            ),
          ..._historyTiles(context, state.languageCode),
        ],
      ),
    );
  }

  Widget _heroStat(String label, String value) => Column(
        children: [
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            label,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.8),
              fontSize: 12,
            ),
          ),
        ],
      );

  Widget _progressBar(double start, double current, double target) {
    final total = (start - target).abs();
    final done = total == 0
        ? 1.0
        : ((start - current) * (target < start ? 1 : -1) / total)
            .clamp(0.0, 1.0);
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: LinearProgressIndicator(
        value: done.toDouble(),
        minHeight: 10,
        color: Colors.white,
        backgroundColor: Colors.white.withValues(alpha: 0.22),
      ),
    );
  }

  List<Widget> _historyTiles(BuildContext context, String lang) {
    final cs = Theme.of(context).colorScheme;
    final rev = _all.reversed.toList();
    return [
      for (var i = 0; i < rev.length; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Card(
            child: ListTile(
              leading: IconBadge(
                icon: Icons.monitor_weight_rounded,
                color: cs.primary,
                size: 40,
              ),
              title: Text(
                '${fmt1(rev[i].weightKg)} kg',
                style:
                    const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5),
              ),
              subtitle: Text(
                DateFormat.yMMMEd(lang).format(parseDay(rev[i].date)),
              ),
              trailing: i + 1 < rev.length
                  ? _delta(rev[i].weightKg - rev[i + 1].weightKg)
                  : null,
              onTap: () => _edit(rev[i]),
            ),
          ),
        ),
    ];
  }

  Widget _delta(double d) {
    if (d.abs() < 0.05) {
      return const MacroPill(text: '0.0 kg', color: Color(0xFF64748B));
    }
    final up = d > 0;
    final c = up ? const Color(0xFFF59E0B) : const Color(0xFF10B981);
    return MacroPill(
      text: '${up ? '+' : '-'}${fmt1(d.abs())} kg',
      color: c,
    );
  }
}

/// Line chart of weight over time with a dashed target line.
class WeightChart extends StatelessWidget {
  final List<WeightLog> logs;
  final double target;
  final String lang;
  const WeightChart({
    super.key,
    required this.logs,
    required this.target,
    required this.lang,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final first = parseDay(logs.first.date);
    double x(WeightLog w) =>
        parseDay(w.date).difference(first).inDays.toDouble();
    final spots = [for (final w in logs) FlSpot(x(w), w.weightKg)];
    final values = [...logs.map((w) => w.weightKg), target];
    final minY = (values.reduce(math.min) - 2).floorToDouble();
    final maxY = (values.reduce(math.max) + 2).ceilToDouble();
    final maxX = math.max(spots.last.x, 1).toDouble();
    final df = DateFormat.Md(lang);

    return LineChart(
      LineChartData(
        minX: 0,
        maxX: maxX,
        minY: minY,
        maxY: maxY,
        gridData: FlGridData(
          drawVerticalLine: false,
          getDrawingHorizontalLine: (_) => FlLine(
            color: cs.outlineVariant.withValues(alpha: 0.4),
            strokeWidth: 1,
          ),
        ),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 36,
              getTitlesWidget: (v, meta) => SideTitleWidget(
                meta: meta,
                child: Text(fmt0(v), style: Theme.of(context).textTheme.bodySmall),
              ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 28,
              interval: math.max(1, (maxX / 4).ceilToDouble()),
              getTitlesWidget: (v, meta) => SideTitleWidget(
                meta: meta,
                child: Text(
                  df.format(first.add(Duration(days: v.round()))),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ),
          ),
        ),
        extraLinesData: ExtraLinesData(
          horizontalLines: [
            HorizontalLine(
              y: target,
              color: const Color(0xFFF59E0B),
              strokeWidth: 2,
              dashArray: [6, 4],
              label: HorizontalLineLabel(
                show: true,
                alignment: Alignment.topRight,
                style: const TextStyle(
                  color: Color(0xFFF59E0B),
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
                labelResolver: (l) => '🎯 ${fmt1(target)} kg',
              ),
            ),
          ],
        ),
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            getTooltipColor: (_) => cs.inverseSurface,
            getTooltipItems: (items) => items
                .map(
                  (s) => LineTooltipItem(
                    '${fmt1(s.y)} kg\n${df.format(first.add(Duration(days: s.x.round())))}',
                    TextStyle(
                      color: cs.onInverseSurface,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                )
                .toList(),
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            isCurved: true,
            curveSmoothness: 0.22,
            preventCurveOverShooting: true,
            color: cs.primary,
            barWidth: 3.5,
            isStrokeCapRound: true,
            dotData: FlDotData(show: spots.length <= 40),
            belowBarData: BarAreaData(
              show: true,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  cs.primary.withValues(alpha: 0.32),
                  cs.primary.withValues(alpha: 0.0),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
