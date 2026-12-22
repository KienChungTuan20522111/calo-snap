import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../db.dart';
import '../l10n.dart';
import '../models.dart';
import '../state.dart';
import '../widgets/common.dart';
import 'weight_screen.dart';

class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key});

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  int _days = 7;
  int _loadedRevision = -1;
  int _loadedDays = 0;
  List<DateTime> _dates = [];
  Map<String, Totals> _byDay = {};
  List<WeightLog> _weights = [];

  Future<void> _load() async {
    final today = DateTime.now();
    final dates = [
      for (var i = _days - 1; i >= 0; i--)
        DateTime(today.year, today.month, today.day).subtract(Duration(days: i))
    ];
    final from = dayKey(dates.first), to = dayKey(dates.last);
    final foods = await AppDatabase.instance.foodsBetween(from, to);
    final map = <String, Totals>{};
    for (final f in foods) {
      map.putIfAbsent(f.date, Totals.new).add(f);
    }
    final w = await AppDatabase.instance.weights(from: from);
    if (!mounted) return;
    setState(() {
      _dates = dates;
      _byDay = map;
      _weights = w;
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    if (state.revision != _loadedRevision || _loadedDays != _days) {
      _loadedRevision = state.revision;
      _loadedDays = _days;
      WidgetsBinding.instance.addPostFrameCallback((_) => _load());
    }
    final goal = state.dailyGoal;
    final logged = _byDay.values.where((t) => t.calories > 0).toList();
    final avg = logged.isEmpty
        ? 0.0
        : logged.fold<double>(0, (s, t) => s + t.calories) / logged.length;
    final onTarget =
        logged.where((t) => (t.calories - goal).abs() <= goal * 0.1).length;
    final macro = Totals();
    for (final t in logged) {
      macro
        ..protein += t.protein
        ..carbs += t.carbs
        ..fat += t.fat;
    }

    return Scaffold(
      appBar: AppBar(title: Text(context.t('navStats'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
        children: [
          SegmentedButton<int>(
            segments: [
              ButtonSegment(value: 7, label: Text(context.t('week'))),
              ButtonSegment(value: 30, label: Text(context.t('month'))),
            ],
            selected: {_days},
            onSelectionChanged: (s) => setState(() => _days = s.first),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  StatTile(
                      icon: Icons.local_fire_department_outlined,
                      label: context.t('avgPerDay'),
                      value: '${fmt0(avg)} kcal'),
                  StatTile(
                      icon: Icons.event_available_outlined,
                      label: context.t('daysLogged'),
                      value: '${logged.length}/$_days'),
                  StatTile(
                      icon: Icons.verified_outlined,
                      label: context.t('daysOnTarget'),
                      value: '$onTarget'),
                ],
              ),
            ),
          ),
          SectionTitle(context.t('caloriesChart')),
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 20, 16, 8),
              child: SizedBox(
                height: 240,
                child: _dates.isEmpty
                    ? const SizedBox()
                    : _CaloriesBarChart(
                        dates: _dates,
                        byDay: _byDay,
                        goal: goal,
                        lang: state.languageCode,
                      ),
              ),
            ),
          ),
          SectionTitle(context.t('macroAvg')),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: logged.isEmpty
                  ? SizedBox(height: 80, child: Center(child: Text(context.t('noData'))))
                  : _MacroPie(
                      protein: macro.protein / logged.length,
                      carbs: macro.carbs / logged.length,
                      fat: macro.fat / logged.length,
                    ),
            ),
          ),
          SectionTitle(context.t('weightTrend')),
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 20, 20, 8),
              child: SizedBox(
                height: 200,
                child: _weights.isEmpty
                    ? Center(child: Text(context.t('noWeight')))
                    : WeightChart(
                        logs: _weights,
                        target: state.profile!.targetWeightKg,
                        lang: state.languageCode),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CaloriesBarChart extends StatelessWidget {
  final List<DateTime> dates;
  final Map<String, Totals> byDay;
  final int goal;
  final String lang;
  const _CaloriesBarChart(
      {required this.dates, required this.byDay, required this.goal, required this.lang});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final values = [for (final d in dates) byDay[dayKey(d)]?.calories ?? 0.0];
    final maxY = (math.max(values.reduce(math.max), goal.toDouble()) * 1.15 / 100).ceil() * 100.0;
    final many = dates.length > 10;
    final fmt = many ? DateFormat.d(lang) : DateFormat.E(lang);

    return BarChart(
      BarChartData(
        maxY: maxY,
        minY: 0,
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
              reservedSize: 40,
              getTitlesWidget: (v, meta) => SideTitleWidget(
                meta: meta,
                child: Text(fmt0(v), style: Theme.of(context).textTheme.bodySmall),
              ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 24,
              getTitlesWidget: (v, meta) {
                final i = v.toInt();
                if (i < 0 || i >= dates.length) return const SizedBox();
                if (many && i % 5 != 0 && i != dates.length - 1) return const SizedBox();
                return SideTitleWidget(
                  meta: meta,
                  child: Text(fmt.format(dates[i]), style: Theme.of(context).textTheme.bodySmall),
                );
              },
            ),
          ),
        ),
        extraLinesData: ExtraLinesData(horizontalLines: [
          HorizontalLine(
            y: goal.toDouble(),
            color: cs.tertiary,
            strokeWidth: 2,
            dashArray: [6, 4],
            label: HorizontalLineLabel(
              show: true,
              alignment: Alignment.topRight,
              style: TextStyle(color: cs.tertiary, fontSize: 11, fontWeight: FontWeight.w600),
              labelResolver: (_) => '$goal',
            ),
          ),
        ]),
        barTouchData: BarTouchData(
          touchTooltipData: BarTouchTooltipData(
            getTooltipColor: (_) => cs.inverseSurface,
            getTooltipItem: (group, gi, rod, ri) => BarTooltipItem(
              '${DateFormat.MMMd(lang).format(dates[group.x])}\n${fmt0(rod.toY)} kcal',
              TextStyle(color: cs.onInverseSurface, fontWeight: FontWeight.w600),
            ),
          ),
        ),
        barGroups: [
          for (var i = 0; i < values.length; i++)
            BarChartGroupData(x: i, barRods: [
              BarChartRodData(
                toY: values[i],
                width: many ? 6 : 18,
                borderRadius: BorderRadius.circular(4),
                color: values[i] > goal * 1.1 ? cs.error : cs.primary,
              ),
            ]),
        ],
      ),
    );
  }
}

class _MacroPie extends StatelessWidget {
  final double protein, carbs, fat;
  const _MacroPie({required this.protein, required this.carbs, required this.fat});

  @override
  Widget build(BuildContext context) {
    final pk = protein * 4, ck = carbs * 4, fk = fat * 9;
    final total = pk + ck + fk;
    String pct(double v) => total == 0 ? '0%' : '${(v / total * 100).round()}%';
    Widget legend(Color c, String label, double grams, double kcal) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(children: [
            Container(width: 12, height: 12, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
            const SizedBox(width: 8),
            Expanded(child: Text(label)),
            Text('${fmt0(grams)} g • ${pct(kcal)}',
                style: const TextStyle(fontWeight: FontWeight.w600)),
          ]),
        );
    return Row(
      children: [
        SizedBox(
          width: 120,
          height: 120,
          child: PieChart(PieChartData(
            sectionsSpace: 2,
            centerSpaceRadius: 30,
            sections: [
              PieChartSectionData(value: pk, color: kProteinColor, radius: 26, showTitle: false),
              PieChartSectionData(value: ck, color: kCarbsColor, radius: 26, showTitle: false),
              PieChartSectionData(value: fk, color: kFatColor, radius: 26, showTitle: false),
            ],
          )),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(children: [
            legend(kProteinColor, context.t('protein'), protein, pk),
            legend(kCarbsColor, context.t('carbs'), carbs, ck),
            legend(kFatColor, context.t('fat'), fat, fk),
          ]),
        ),
      ],
    );
  }
}
