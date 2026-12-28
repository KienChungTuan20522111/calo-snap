import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../db.dart';
import '../l10n.dart';
import '../models.dart';
import '../services/gemini_service.dart';
import '../state.dart';
import '../utils/micronutrients.dart';
import '../widgets/common.dart';
import 'settings_screen.dart';
import 'today_screen.dart';

class NutritionScreen extends StatefulWidget {
  const NutritionScreen({super.key});

  @override
  State<NutritionScreen> createState() => _NutritionScreenState();
}

class _NutritionScreenState extends State<NutritionScreen> {
  bool _sevenDayAvg = false;
  DateTime _day = DateTime.now();
  Totals _todayTotals = Totals();
  Totals _weekAvgTotals = Totals();
  int _loggedDaysInWeek = 0;
  int _loadedRevision = -1;
  String _loadedDay = '';

  bool _aiLoading = false;
  String? _aiError;
  AiDietPlan? _aiPlan;

  Future<void> _load() async {
    final dayStr = dayKey(_day);
    final dayEntries = await AppDatabase.instance.foodsForDay(dayStr);
    final tToday = Totals();
    for (final e in dayEntries) {
      tToday.add(e);
    }

    final now = DateTime.now();
    final end = DateTime(now.year, now.month, now.day);
    final start = end.subtract(const Duration(days: 6));
    final weekFoods = await AppDatabase.instance.foodsBetween(
      dayKey(start),
      dayKey(end),
    );
    final byDay = <String, Totals>{};
    for (final e in weekFoods) {
      byDay.putIfAbsent(e.date, Totals.new).add(e);
    }
    final activeDays = byDay.values.where((t) => t.calories > 0).toList();
    final sumWeek = Totals();
    for (final t in activeDays) {
      sumWeek.addTotals(t);
    }
    final avgWeek =
        activeDays.isEmpty ? Totals() : sumWeek.dividedBy(activeDays.length);

    if (!mounted) return;
    setState(() {
      _todayTotals = tToday;
      _weekAvgTotals = avgWeek;
      _loggedDaysInWeek = activeDays.length;
      _loadedDay = dayStr;
    });
  }

  void _shiftDay(int delta) {
    setState(() {
      _day = _day.add(Duration(days: delta));
      _aiPlan = null;
      _aiError = null;
    });
    _load();
  }

  String _dayLabel(BuildContext context) {
    final now = DateTime.now();
    final k = dayKey(_day);
    if (k == dayKey(now)) return context.t('today');
    if (k == dayKey(now.subtract(const Duration(days: 1)))) {
      return context.t('yesterday');
    }
    return DateFormat.MMMd(context.read<AppState>().languageCode).format(_day);
  }

  String _fmtVal(double v, int decimals) => decimals > 0 ? fmt1(v) : fmt0(v);

  Future<void> _quickLogFood({
    required String name,
    required double grams,
    required double calories,
    required double protein,
    required double carbs,
    required double fat,
    required Map<String, double> micros,
  }) async {
    final state = context.read<AppState>();
    final meal = defaultMealForNow();
    final targetDate = _sevenDayAvg ? DateTime.now() : _day;
    final now = DateTime.now();
    await AppDatabase.instance.upsertFood(
      FoodEntry(
        id: const Uuid().v4(),
        date: dayKey(targetDate),
        time: now.millisecondsSinceEpoch,
        meal: meal,
        name: name,
        grams: grams,
        calories: calories,
        protein: protein,
        carbs: carbs,
        fat: fat,
        micros: micros,
        updatedAt: now.millisecondsSinceEpoch,
      ),
    );
    await state.dataChanged();
    if (!mounted) return;
    showSnack(
      context,
      context.tRead('loggedFoodMsg', {
        'name': name,
        'meal': context.tRead(meal.name),
      }),
    );
  }

  Future<void> _generateAiPlan(
    Totals totals,
    DietAdviceReport report,
    List<NutrientEval> evals,
  ) async {
    final state = context.read<AppState>();
    if (state.geminiApiKey.isEmpty) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => const SettingsScreen(standalone: true),
        ),
      );
      return;
    }
    setState(() {
      _aiLoading = true;
      _aiError = null;
    });
    try {
      final svc = GeminiService(
        apiKey: state.geminiApiKey,
        model: state.geminiModel,
      );
      final macros = state.macros;
      final intakeSummary = [
        'Protein ${fmt0(totals.protein)}/${fmt0(macros.protein)}g',
        'Carbs ${fmt0(totals.carbs)}/${fmt0(macros.carbs)}g',
        'Fat ${fmt0(totals.fat)}/${fmt0(macros.fat)}g',
        for (final e in evals)
          '${e.spec.key} ${_fmtVal(e.value, e.spec.decimals)}/${_fmtVal(e.target, e.spec.decimals)}${e.spec.unit}',
      ].join(', ');
      final gapsSummary = report.gaps
          .take(6)
          .map(
            (g) =>
                '${g.label} (need +${fmt1(g.deficit)}${g.unit})',
          )
          .join(', ');
      final warningsSummary = report.warnings
          .map(
            (w) =>
                '${w.nutrientLabel} (${fmt0(w.current)}/${fmt0(w.limit)}${w.unit})',
          )
          .join(', ');
      final plan = await svc.suggestDiet(
        lang: state.languageCode,
        goalName: state.profile?.goal.name ?? 'maintain',
        calorieGoal: state.dailyGoal,
        eatenCalories: totals.calories,
        intakeSummary: intakeSummary,
        gapsSummary: gapsSummary,
        warningsSummary: warningsSummary,
      );
      if (!mounted) return;
      setState(() => _aiPlan = plan);
    } catch (e) {
      if (mounted) {
        setState(() => _aiError = '${context.tRead('analyzeFailed')}: $e');
      }
    } finally {
      if (mounted) setState(() => _aiLoading = false);
    }
  }

  void _showNutrientDetailSheet(
    BuildContext context,
    NutrientEval e,
    double remainingKcal,
  ) {
    final lang = context.read<AppState>().languageCode;
    final cs = Theme.of(context).colorScheme;
    final foods = e.spec.goalType == NutrientGoalType.minimum
        ? DietAdvisor.foodsForNutrient(
            e.spec.key,
            maxCalories: remainingKcal,
            limit: 5,
          )
        : const <SuggestedFood>[];

    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 20),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    IconBadge(
                      icon: e.spec.icon,
                      color: e.spec.color,
                      size: 46,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            e.spec.label(lang),
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${_fmtVal(e.value, e.spec.decimals)} / ${_fmtVal(e.target, e.spec.decimals)} ${e.spec.unit} '
                            '(${e.spec.goalType == NutrientGoalType.minimum ? ctx.t('targetPrefix') : ctx.t('limitPrefix')} ${_fmtVal(e.target, e.spec.decimals)} ${e.spec.unit})',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    _statusPill(ctx, e.status),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  e.spec.role(lang),
                  style: TextStyle(fontSize: 13.5, color: cs.onSurface),
                ),
                if (foods.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text(
                    ctx.t('topFoodsFor', {'name': e.spec.label(lang)}),
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14.5,
                    ),
                  ),
                  const SizedBox(height: 8),
                  for (final f in foods)
                    Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        dense: true,
                        title: Text(
                          f.title(lang),
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          '${f.portionLabel(lang)} • ${fmt0(f.calories)} kcal • '
                          '+${_fmtVal(f.amountOf(e.spec.key), e.spec.decimals)} ${e.spec.unit}',
                        ),
                        trailing: FilledButton.tonal(
                          onPressed: () {
                            Navigator.pop(ctx);
                            _quickLogFood(
                              name: f.title(lang),
                              grams: f.grams,
                              calories: f.calories,
                              protein: f.protein,
                              carbs: f.carbs,
                              fat: f.fat,
                              micros: f.micros,
                            );
                          },
                          child: Text(ctx.t('quickLogBtn')),
                        ),
                      ),
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final cs = Theme.of(context).colorScheme;
    final lang = state.languageCode;
    if (state.revision != _loadedRevision || _loadedDay != dayKey(_day)) {
      _loadedRevision = state.revision;
      _loadedDay = dayKey(_day);
      WidgetsBinding.instance.addPostFrameCallback((_) => _load());
    }

    final totals = _sevenDayAvg ? _weekAvgTotals : _todayTotals;
    final goal = state.dailyGoal;
    final macros = state.macros;
    final evals = evaluateAllNutrients(totals, state.profile, goal);
    final report = DietAdvisor.analyze(
      totals: totals,
      profile: state.profile,
      calorieGoal: goal,
      macroGoals: macros,
      lang: lang,
    );

    final minEvals = evals
        .where((e) => e.spec.goalType == NutrientGoalType.minimum)
        .toList();
    final metCount =
        minEvals.where((e) => e.status == NutrientStatus.met).length;
    final isToday = dayKey(_day) == dayKey(DateTime.now());

    return Scaffold(
      appBar: AppBar(
        title: Text(context.t('nutritionTitle')),
        actions: [
          if (!_sevenDayAvg)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Container(
                decoration: BoxDecoration(
                  color: cs.surfaceContainerHighest.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _shiftDay(-1),
                      icon: const Icon(Icons.chevron_left_rounded, size: 20),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Text(
                        _dayLabel(context),
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: isToday ? null : () => _shiftDay(1),
                      icon: const Icon(Icons.chevron_right_rounded, size: 20),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
          children: [
            // Mode Switch: Today vs 7-Day Average
            SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(
                  value: false,
                  icon: const Icon(Icons.today_rounded, size: 18),
                  label: Text(context.t('todayIntake')),
                ),
                ButtonSegment(
                  value: true,
                  icon: const Icon(Icons.date_range_rounded, size: 18),
                  label: Text(
                    _loggedDaysInWeek > 0
                        ? '${context.t('avg7Days')} ($_loggedDaysInWeek/7)'
                        : context.t('avg7Days'),
                  ),
                ),
              ],
              selected: {_sevenDayAvg},
              onSelectionChanged: (s) => setState(() {
                _sevenDayAvg = s.first;
                _aiPlan = null;
                _aiError = null;
              }),
            ),
            const SizedBox(height: 12),

            // Score Hero Card
            _buildScoreHero(context, totals, report, metCount, minEvals.length),

            const SizedBox(height: 12),
            // Primary Macros Row
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Expanded(
                      child: MacroBar(
                        label: context.t('protein'),
                        value: totals.protein,
                        goal: macros.protein,
                        color: kProteinColor,
                        icon: Icons.fitness_center_rounded,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: MacroBar(
                        label: context.t('carbs'),
                        value: totals.carbs,
                        goal: macros.carbs,
                        color: kCarbsColor,
                        icon: Icons.grain_rounded,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: MacroBar(
                        label: context.t('fat'),
                        value: totals.fat,
                        goal: macros.fat,
                        color: kFatColor,
                        icon: Icons.water_drop_rounded,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Diet Suggestions Section
            SectionTitle(context.t('dietSuggestions')),
            _buildSuggestionsSection(context, totals, report, evals, lang),

            // Grouped Micronutrient Progress Bars
            SectionTitle(context.t('groupExtendedMacros')),
            _buildNutrientGroupCard(
              context,
              evals
                  .where((e) => e.spec.group == NutrientGroup.extendedMacro)
                  .toList(),
              report.remainingCalories,
              lang,
            ),

            SectionTitle(context.t('groupMinerals')),
            _buildNutrientGroupCard(
              context,
              evals
                  .where((e) => e.spec.group == NutrientGroup.mineral)
                  .toList(),
              report.remainingCalories,
              lang,
            ),

            SectionTitle(context.t('groupVitamins')),
            _buildNutrientGroupCard(
              context,
              evals
                  .where((e) => e.spec.group == NutrientGroup.vitamin)
                  .toList(),
              report.remainingCalories,
              lang,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildScoreHero(
    BuildContext context,
    Totals totals,
    DietAdviceReport report,
    int metCount,
    int totalMinCount,
  ) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: heroGradient(context),
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF10B981).withValues(alpha: 0.22),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 78,
            height: 78,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: 0.18),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.55),
                width: 3,
              ),
            ),
            alignment: Alignment.center,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${report.score}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 26,
                    fontWeight: FontWeight.w900,
                    height: 1.05,
                  ),
                ),
                Text(
                  '/100',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.8),
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.t('nutritionScore'),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  context.t('nutritionScoreSub'),
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.85),
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _heroChip(
                      Icons.check_circle_outline_rounded,
                      context.t(
                        'targetsMet',
                        {'n': metCount, 'total': totalMinCount},
                      ),
                    ),
                    if (report.warnings.isNotEmpty)
                      _heroChip(
                        Icons.warning_amber_rounded,
                        context.t('limitsAlert', {'n': report.warnings.length}),
                        warn: true,
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _heroChip(IconData icon, String text, {bool warn = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: warn
            ? const Color(0xFFFDA4AF).withValues(alpha: 0.28)
            : Colors.white.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: Colors.white),
          const SizedBox(width: 4),
          Text(
            text,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSuggestionsSection(
    BuildContext context,
    Totals totals,
    DietAdviceReport report,
    List<NutrientEval> evals,
    String lang,
  ) {
    final cs = Theme.of(context).colorScheme;
    if (totals.calories <= 0) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              const IconBadge(
                icon: Icons.restaurant_menu_rounded,
                color: Color(0xFF10B981),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  context.t('noIntakeYetAdvice'),
                  style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Upper-limit warnings (if any)
        for (final w in report.warnings)
          Card(
            margin: const EdgeInsets.only(bottom: 10),
            color: w.color.withValues(alpha: 0.10),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.warning_amber_rounded, color: w.color, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${w.nutrientLabel}: ${fmt0(w.current)} / ${fmt0(w.limit)} ${w.unit}',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: w.color,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    w.advice,
                    style: TextStyle(fontSize: 12.5, color: cs.onSurface),
                  ),
                ],
              ),
            ),
          ),

        // 2. Nutrient gaps -> concrete Vietnamese foods to eat!
        if (report.gaps.isEmpty && report.warnings.isEmpty)
          Card(
            margin: const EdgeInsets.only(bottom: 10),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  const IconBadge(
                    icon: Icons.verified_rounded,
                    color: Color(0xFF10B981),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.t('allBalancedTitle'),
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          context.t('allBalancedSub'),
                          style: TextStyle(
                            fontSize: 12.5,
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

        if (report.gaps.isNotEmpty)
          Card(
            margin: const EdgeInsets.only(bottom: 10),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const IconBadge(
                        icon: Icons.tips_and_updates_rounded,
                        color: Color(0xFF10B981),
                        size: 38,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          context.t('whatToEatTitle'),
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  for (var idx = 0;
                      idx < report.gaps.take(5).length;
                      idx++) ...[
                    if (idx > 0)
                      Divider(
                        height: 20,
                        color: cs.outlineVariant.withValues(alpha: 0.35),
                      ),
                    _buildGapBlock(context, report.gaps[idx], lang),
                  ],
                ],
              ),
            ),
          ),

        // 3. Gemini AI Personalized Meal Recommendations Button & Result Card
        _buildAiAdvisorCard(context, totals, report, evals),
      ],
    );
  }

  Widget _buildGapBlock(BuildContext context, NutrientGap gap, String lang) {
    final cs = Theme.of(context).colorScheme;
    final spec = nutrientSpecByKey(gap.key);
    final decimals = spec?.decimals ?? 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(gap.icon, size: 17, color: gap.color),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                gap.label,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                ),
              ),
            ),
            MacroPill(
              text: context.t('lackingTag', {
                'val': _fmtVal(gap.deficit, decimals),
                'unit': gap.unit,
              }),
              color: gap.color,
            ),
          ],
        ),
        const SizedBox(height: 8),
        for (final f in gap.foods.take(2))
          Container(
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: cs.surfaceContainerHighest.withValues(alpha: 0.38),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        f.title(lang),
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${f.portionLabel(lang)} • ${fmt0(f.calories)} kcal • '
                        '+${_fmtVal(f.amountOf(gap.key), decimals)} ${gap.unit} ${gap.label}',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                TextButton(
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    backgroundColor: gap.color.withValues(alpha: 0.12),
                    foregroundColor: gap.color,
                  ),
                  onPressed: () => _quickLogFood(
                    name: f.title(lang),
                    grams: f.grams,
                    calories: f.calories,
                    protein: f.protein,
                    carbs: f.carbs,
                    fat: f.fat,
                    micros: f.micros,
                  ),
                  child: Text(
                    context.t('quickLogBtn'),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildAiAdvisorCard(
    BuildContext context,
    Totals totals,
    DietAdviceReport report,
    List<NutrientEval> evals,
  ) {
    final cs = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const IconBadge(
                  icon: Icons.auto_awesome_rounded,
                  color: kAiViolet,
                  size: 40,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.t('aiSuggestBtn'),
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14.5,
                        ),
                      ),
                      Text(
                        context.t('aiSuggestSub'),
                        style: TextStyle(
                          fontSize: 12,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _aiLoading
                    ? null
                    : () => _generateAiPlan(totals, report, evals),
                style: FilledButton.styleFrom(
                  backgroundColor: kAiViolet,
                  foregroundColor: Colors.white,
                ),
                icon: _aiLoading
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.auto_awesome_rounded, size: 18),
                label: Text(
                  context.t(_aiLoading ? 'aiSuggestLoading' : 'aiSuggestBtn'),
                ),
              ),
            ),
            if (_aiError != null) ...[
              const SizedBox(height: 10),
              Text(
                _aiError!,
                style: TextStyle(color: cs.error, fontSize: 12.5),
              ),
            ],
            if (_aiPlan != null) ...[
              const SizedBox(height: 14),
              if (_aiPlan!.summary.isNotEmpty)
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: kAiViolet.withValues(alpha: 0.09),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    _aiPlan!.summary,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              const SizedBox(height: 10),
              for (final m in _aiPlan!.meals)
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: cs.surfaceContainerHighest.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              m.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 14,
                              ),
                            ),
                          ),
                          TextButton(
                            style: TextButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              backgroundColor:
                                  kAiViolet.withValues(alpha: 0.14),
                              foregroundColor: kAiViolet,
                            ),
                            onPressed: () => _quickLogFood(
                              name: m.name,
                              grams: m.grams,
                              calories: m.calories,
                              protein: m.protein,
                              carbs: m.carbs,
                              fat: m.fat,
                              micros: m.micros,
                            ),
                            child: Text(
                              context.t('quickLogBtn'),
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (m.why.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          m.why,
                          style: TextStyle(
                            fontSize: 12,
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                      ],
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 5,
                        runSpacing: 4,
                        children: [
                          MacroPill(
                            text: '${fmt0(m.calories)} kcal',
                            color: kAiViolet,
                          ),
                          MacroPill(
                            text: 'P ${fmt0(m.protein)}g',
                            color: kProteinColor,
                          ),
                          for (final h in m.highlights.take(3))
                            MacroPill(
                              text: h,
                              color: const Color(0xFF10B981),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              if (_aiPlan!.tips.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  context.t('aiTipsTitle'),
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 4),
                for (final tip in _aiPlan!.tips)
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('• ',
                            style: TextStyle(fontWeight: FontWeight.w800)),
                        Expanded(
                          child: Text(
                            tip,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildNutrientGroupCard(
    BuildContext context,
    List<NutrientEval> items,
    double remainingKcal,
    String lang,
  ) {
    final cs = Theme.of(context).colorScheme;
    return Card(
      child: Column(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0)
              Divider(
                height: 1,
                color: cs.outlineVariant.withValues(alpha: 0.28),
              ),
            _buildNutrientRow(context, items[i], remainingKcal, lang),
          ],
        ],
      ),
    );
  }

  Widget _buildNutrientRow(
    BuildContext context,
    NutrientEval e,
    double remainingKcal,
    String lang,
  ) {
    final cs = Theme.of(context).colorScheme;
    final barProgress = e.ratio.clamp(0.0, 1.0);
    final isLimit = e.spec.goalType == NutrientGoalType.maximum;
    final barColor = switch (e.status) {
      NutrientStatus.excess => cs.error,
      NutrientStatus.watch => const Color(0xFFF59E0B),
      NutrientStatus.met => const Color(0xFF10B981),
      _ => e.spec.color,
    };

    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () => _showNutrientDetailSheet(context, e, remainingKcal),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Column(
          children: [
            Row(
              children: [
                IconBadge(icon: e.spec.icon, color: e.spec.color, size: 34),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              e.spec.label(lang),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                              ),
                            ),
                          ),
                          if (isLimit) ...[
                            const SizedBox(width: 5),
                            Text(
                              '(${context.t('limitPrefix')} ${_fmtVal(e.target, e.spec.decimals)}${e.spec.unit})',
                              style: TextStyle(
                                fontSize: 11,
                                color: cs.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                _statusPill(context, e.status),
                const SizedBox(width: 8),
                Text(
                  '${_fmtVal(e.value, e.spec.decimals)} / ${_fmtVal(e.target, e.spec.decimals)} ${e.spec.unit}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: barProgress,
                minHeight: 6.5,
                color: barColor,
                backgroundColor: barColor.withValues(alpha: 0.16),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _statusPill(BuildContext context, NutrientStatus s) {
    final (key, color) = switch (s) {
      NutrientStatus.low => ('statusLow', const Color(0xFFF97316)),
      NutrientStatus.near => ('statusNear', const Color(0xFF0EA5E9)),
      NutrientStatus.met => ('statusMet', const Color(0xFF10B981)),
      NutrientStatus.safe => ('statusSafe', const Color(0xFF10B981)),
      NutrientStatus.watch => ('statusWatch', const Color(0xFFF59E0B)),
      NutrientStatus.excess => ('statusExcess', const Color(0xFFE11D48)),
    };
    return MacroPill(text: context.t(key), color: color);
  }
}
