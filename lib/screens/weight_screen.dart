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
        text: existing != null ? fmt1(existing.weightKg) : fmt1(state.currentWeight));
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text(ctx.t('logWeight')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: ctrl,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(labelText: ctx.t('weightKg'), suffixText: 'kg'),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () async {
                  final p = await showDatePicker(
                      context: ctx,
                      initialDate: date,
                      firstDate: DateTime(2015),
                      lastDate: DateTime.now());
                  if (p != null) setD(() => date = p);
                },
                icon: const Icon(Icons.calendar_today, size: 18),
                label: Text(DateFormat.yMMMd(state.languageCode).format(date)),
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
                child: Text(ctx.t('delete')),
              ),
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(ctx.t('cancel'))),
            FilledButton(
              onPressed: () async {
                final v = parseNum(ctrl.text);
                if (v == null || v < 20 || v > 400) return;
                final now = DateTime.now().millisecondsSinceEpoch;
                final key = dayKey(date);
                // One record per day: replace if one exists for that date.
                final sameDay = await AppDatabase.instance.weightForDay(key);
                if (existing != null && existing.date != key) {
                  await AppDatabase.instance.deleteWeight(existing);
                }
                final target = sameDay ?? (existing?.date == key ? existing : null);
                await AppDatabase.instance.upsertWeight(WeightLog(
                  id: target?.id ?? const Uuid().v4(),
                  date: key,
                  weightKg: v,
                  updatedAt: now,
                ));
                if (ctx.mounted) Navigator.pop(ctx, true);
              },
              child: Text(ctx.t('save')),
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
      floatingActionButton: FloatingActionButton(
        onPressed: () => _edit(),
        child: const Icon(Icons.add),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      StatTile(label: context.t('startWeight'), value: '${fmt1(start)} kg'),
                      Column(children: [
                        Text('${fmt1(current)} kg',
                            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                                fontWeight: FontWeight.bold, color: cs.primary)),
                        Text(context.t('currentWeight'),
                            style: Theme.of(context).textTheme.bodySmall),
                      ]),
                      StatTile(label: context.t('targetWeight'), value: '${fmt1(target)} kg'),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _progressBar(context, start, current, target),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      StatTile(
                        label: context.t('change'),
                        value: '${current - start > 0 ? '+' : ''}${fmt1(current - start)} kg',
                      ),
                      StatTile(
                        label: reached ? '🎉' : context.t('toGo'),
                        value: reached ? context.t('reached') : '${fmt1(toGo)} kg',
                      ),
                      StatTile(
                        label: '${context.t('bmi')} • ${context.t(bmiCategoryKey(b))}',
                        value: fmt1(b),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          SegmentedButton<WeightRange>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(value: WeightRange.m1, label: Text(context.t('range1M'))),
              ButtonSegment(value: WeightRange.m3, label: Text(context.t('range3M'))),
              ButtonSegment(value: WeightRange.m6, label: Text(context.t('range6M'))),
              ButtonSegment(value: WeightRange.y1, label: Text(context.t('range1Y'))),
              ButtonSegment(value: WeightRange.all, label: Text(context.t('rangeAll'))),
            ],
            selected: {_range},
            onSelectionChanged: (s) => setState(() => _range = s.first),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 20, 20, 8),
              child: SizedBox(
                height: 240,
                child: _visible.isEmpty
                    ? Center(child: Text(context.t('noWeight')))
                    : WeightChart(logs: _visible, target: target, lang: state.languageCode),
              ),
            ),
          ),
          SectionTitle(context.t('history')),
          if (_all.isEmpty) Center(child: Text(context.t('noWeight'))),
          ..._historyTiles(context, state.languageCode),
        ],
      ),
    );
  }

  Widget _progressBar(BuildContext context, double start, double current, double target) {
    final total = (start - target).abs();
    final done = total == 0
        ? 1.0
        : ((start - current) * (target < start ? 1 : -1) / total).clamp(0.0, 1.0);
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: LinearProgressIndicator(value: done.toDouble(), minHeight: 10),
    );
  }

  List<Widget> _historyTiles(BuildContext context, String lang) {
    final rev = _all.reversed.toList();
    return [
      for (var i = 0; i < rev.length; i++)
        Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            leading: const Icon(Icons.monitor_weight_outlined),
            title: Text('${fmt1(rev[i].weightKg)} kg',
                style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text(DateFormat.yMMMEd(lang).format(parseDay(rev[i].date))),
            trailing: i + 1 < rev.length
                ? _delta(context, rev[i].weightKg - rev[i + 1].weightKg)
                : null,
            onTap: () => _edit(rev[i]),
          ),
        ),
    ];
  }

  Widget _delta(BuildContext context, double d) {
    if (d.abs() < 0.05) return const Text('0');
    final up = d > 0;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(up ? Icons.arrow_upward : Icons.arrow_downward,
          size: 16, color: up ? Colors.orange : Colors.green),
      Text(fmt1(d.abs())),
    ]);
  }
}

/// Line chart of weight over time with a dashed target line.
class WeightChart extends StatelessWidget {
  final List<WeightLog> logs;
  final double target;
  final String lang;
  const WeightChart({super.key, required this.logs, required this.target, required this.lang});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final first = parseDay(logs.first.date);
    double x(WeightLog w) => parseDay(w.date).difference(first).inDays.toDouble();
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
          getDrawingHorizontalLine: (_) =>
              FlLine(color: cs.outlineVariant.withValues(alpha: 0.5), strokeWidth: 1),
        ),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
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
                child: Text(df.format(first.add(Duration(days: v.round()))),
                    style: Theme.of(context).textTheme.bodySmall),
              ),
            ),
          ),
        ),
        extraLinesData: ExtraLinesData(horizontalLines: [
          HorizontalLine(
            y: target,
            color: cs.tertiary,
            strokeWidth: 2,
            dashArray: [6, 4],
            label: HorizontalLineLabel(
              show: true,
              alignment: Alignment.topRight,
              style: TextStyle(color: cs.tertiary, fontSize: 11, fontWeight: FontWeight.w600),
              labelResolver: (l) => '${fmt1(target)} kg',
            ),
          ),
        ]),
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            getTooltipColor: (_) => cs.inverseSurface,
            getTooltipItems: (items) => items
                .map((s) => LineTooltipItem(
                      '${fmt1(s.y)} kg\n${df.format(first.add(Duration(days: s.x.round())))}',
                      TextStyle(color: cs.onInverseSurface, fontWeight: FontWeight.w600),
                    ))
                .toList(),
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            isCurved: true,
            curveSmoothness: 0.2,
            preventCurveOverShooting: true,
            color: cs.primary,
            barWidth: 3,
            dotData: FlDotData(show: spots.length <= 40),
            belowBarData: BarAreaData(
              show: true,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [cs.primary.withValues(alpha: 0.3), cs.primary.withValues(alpha: 0.0)],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
