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
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          SegmentedButton<int>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(
                value: 7,
                icon: const Icon(Icons.date_range_rounded, size: 18),
                label: Text(context.t('week')),
              ),
              ButtonSegment(
                value: 30,
                icon: const Icon(Icons.calendar_month_rounded, size: 18),
                label: Text(context.t('month')),
              ),
            ],
            selected: {_days},
            onSelectionChanged: (s) => setState(() => _days = s.first),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  StatTile(
                    icon: Icons.local_fire_department_rounded,
                    color: const Color(0xFFF97316),
                    label: context.t('avgPerDay'),
                    value: '${fmt0(avg)} kcal',
                  ),
                  StatTile(
                    icon: Icons.event_available_rounded,
                    color: const Color(0xFF0EA5E9),
                    label: context.t('daysLogged'),
                    value: '${logged.length}/$_days',
                  ),
                  StatTile(
                    icon: Icons.verified_rounded,
                    color: const Color(0xFF10B981),
                    label: context.t('daysOnTarget'),
                    value: '$onTarget',
                  ),
                ],
              ),
            ),
          ),
          SectionTitle(context.t('caloriesChart')),
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 20, 16, 10),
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
              padding: const EdgeInsets.all(18),
              child: logged.isEmpty
                  ? SizedBox(
                      height: 80,
                      child: Center(child: Text(context.t('noData'))),
                    )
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
              padding: const EdgeInsets.fromLTRB(8, 20, 20, 10),
              child: SizedBox(
                height: 210,
                child: _weights.isEmpty
                    ? Center(child: Text(context.t('noWeight')))
                    : WeightChart(
                        logs: _weights,
                        target: state.profile!.targetWeightKg,
                        lang: state.languageCode,
                      ),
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
  const _CaloriesBarChart({
    required this.dates,
    required this.byDay,
    required this.goal,
    required this.lang,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final values = [for (final d in dates) byDay[dayKey(d)]?.calories ?? 0.0];
    final maxY =
        (math.max(values.reduce(math.max), goal.toDouble()) * 1.15 / 100)
                .ceil() *
            100.0;
    final many = dates.length > 10;
    final fmt = many ? DateFormat.d(lang) : DateFormat.E(lang);

    return BarChart(
      BarChartData(
        maxY: maxY,
        minY: 0,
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
                if (many && i % 5 != 0 && i != dates.length - 1) {
                  return const SizedBox();
                }
                return SideTitleWidget(
                  meta: meta,
                  child: Text(
                    fmt.format(dates[i]),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                );
              },
            ),
          ),
        ),
        extraLinesData: ExtraLinesData(
          horizontalLines: [
            HorizontalLine(
              y: goal.toDouble(),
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
                labelResolver: (_) => '🎯 $goal',
              ),
            ),
          ],
        ),
        barTouchData: BarTouchData(
          touchTooltipData: BarTouchTooltipData(
            getTooltipColor: (_) => cs.inverseSurface,
            getTooltipItem: (group, gi, rod, ri) => BarTooltipItem(
              '${DateFormat.MMMd(lang).format(dates[group.x])}\n${fmt0(rod.toY)} kcal',
              TextStyle(
                color: cs.onInverseSurface,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        barGroups: [
          for (var i = 0; i < values.length; i++)
            BarChartGroupData(
              x: i,
              barRods: [
                BarChartRodData(
                  toY: values[i],
                  width: many ? 7 : 20,
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(6)),
                  gradient: values[i] > goal * 1.1
                      ? const LinearGradient(
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                          colors: [Color(0xFFE11D48), Color(0xFFFB7185)],
                        )
                      : const LinearGradient(
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                          colors: [Color(0xFF059669), Color(0xFF34D399)],
                        ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _MacroPie extends StatelessWidget {
  final double protein, carbs, fat;
  const _MacroPie({
    required this.protein,
    required this.carbs,
    required this.fat,
  });

  @override
  Widget build(BuildContext context) {
    final pk = protein * 4, ck = carbs * 4, fk = fat * 9;
    final total = pk + ck + fk;
    String pct(double v) => total == 0 ? '0%' : '${(v / total * 100).round()}%';

    Widget legend(Color c, String label, double grams, double kcal) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(
            children: [
              Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  color: c,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              MacroPill(
                text: '${fmt0(grams)}g • ${pct(kcal)}',
                color: c,
              ),
            ],
          ),
        );

    return Row(
      children: [
        SizedBox(
          width: 124,
          height: 124,
          child: Stack(
            alignment: Alignment.center,
            children: [
              PieChart(
                PieChartData(
                  sectionsSpace: 3,
                  centerSpaceRadius: 36,
                  sections: [
                    PieChartSectionData(
                      value: pk,
                      color: kProteinColor,
                      radius: 24,
                      showTitle: false,
                    ),
                    PieChartSectionData(
                      value: ck,
                      color: kCarbsColor,
                      radius: 24,
                      showTitle: false,
                    ),
                    PieChartSectionData(
                      value: fk,
                      color: kFatColor,
                      radius: 24,
                      showTitle: false,
                    ),
                  ],
                ),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    fmt0(total),
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 15,
                    ),
                  ),
                  const Text('kcal', style: TextStyle(fontSize: 10)),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(width: 18),
        Expanded(
          child: Column(
            children: [
              legend(kProteinColor, context.t('protein'), protein, pk),
              legend(kCarbsColor, context.t('carbs'), carbs, ck),
              legend(kFatColor, context.t('fat'), fat, fk),
            ],
          ),
        ),
      ],
    );
  }
}
