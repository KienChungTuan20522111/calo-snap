import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../db.dart';
import '../l10n.dart';
import '../models.dart';
import '../state.dart';
import '../utils/micronutrients.dart';
import '../widgets/common.dart';
import 'analyze_screen.dart';

MealType defaultMealForNow() {
  final h = DateTime.now().hour;
  if (h < 10) return MealType.breakfast;
  if (h < 14) return MealType.lunch;
  if (h < 17) return MealType.snack;
  if (h < 21) return MealType.dinner;
  return MealType.snack;
}

IconData mealIcon(MealType m) => switch (m) {
      MealType.breakfast => Icons.wb_twilight_rounded,
      MealType.lunch => Icons.wb_sunny_rounded,
      MealType.dinner => Icons.nights_stay_rounded,
      MealType.snack => Icons.cookie_rounded,
    };

Color mealColor(MealType m) => switch (m) {
      MealType.breakfast => const Color(0xFFF97316),
      MealType.lunch => const Color(0xFF10B981),
      MealType.dinner => const Color(0xFF6366F1),
      MealType.snack => const Color(0xFFEC4899),
    };

class TodayScreen extends StatefulWidget {
  final VoidCallback? onOpenNutrition;

  const TodayScreen({super.key, this.onOpenNutrition});

  @override
  State<TodayScreen> createState() => TodayScreenState();
}

class TodayScreenState extends State<TodayScreen> {
  DateTime _day = DateTime.now();
  List<FoodEntry> _entries = [];
  int _loadedRevision = -1;
  String _loadedDay = '';
  bool _capturing = false;

  /// Invoked when the user taps a button on the Android Home Screen Widget.
  Future<void> triggerWidgetAction(String action) async {
    setState(() => _day = DateTime.now());
    await _load();
    if (!mounted) return;
    final meal = defaultMealForNow();
    if (action == 'quick_snap') {
      await _capture(ImageSource.camera, meal, quickMode: true);
    } else if (action == 'quick_describe') {
      await _describe(meal, true);
    }
  }

  Future<void> _load() async {
    final key = dayKey(_day);
    final list = await AppDatabase.instance.foodsForDay(key);
    if (!mounted) return;
    setState(() {
      _entries = list;
      _loadedDay = key;
    });
  }

  void _shiftDay(int d) {
    setState(() => _day = _day.add(Duration(days: d)));
    _load();
  }

  Future<void> _pickDay() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _day,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (picked != null) {
      setState(() => _day = picked);
      _load();
    }
  }

  String _dayLabel(BuildContext context) {
    final now = DateTime.now();
    final k = dayKey(_day);
    if (k == dayKey(now)) return context.t('today');
    if (k == dayKey(now.subtract(const Duration(days: 1)))) {
      return context.t('yesterday');
    }
    return DateFormat.MMMEd(context.read<AppState>().languageCode).format(_day);
  }

  Future<void> _capture(
    ImageSource source,
    MealType meal, {
    bool quickMode = true,
  }) async {
    if (_capturing) return;
    _capturing = true;
    AnalyzeOutcome? outcome;
    try {
      final picker = ImagePicker();
      final XFile? x = await picker.pickImage(
        source: source,
        maxWidth: 1280,
        maxHeight: 1280,
        imageQuality: 80,
      );
      if (x == null || !mounted) return;
      final dir = Directory(
        p.join((await getApplicationDocumentsDirectory()).path, 'photos'),
      );
      await dir.create(recursive: true);
      final dest = p.join(dir.path, '${const Uuid().v4()}.jpg');
      await File(x.path).copy(dest);
      if (!mounted) return;
      outcome = await Navigator.of(context).push<AnalyzeOutcome>(
        MaterialPageRoute(
          builder: (_) => AnalyzeScreen(
            mode: AnalyzeMode.photo,
            quickMode: quickMode,
            imagePath: dest,
            day: _day,
            meal: meal,
          ),
        ),
      );
    } finally {
      _capturing = false;
    }
    if (outcome == AnalyzeOutcome.savedAndSnapNext && mounted) {
      await _capture(ImageSource.camera, meal, quickMode: true);
    }
  }

  Future<void> _describe([MealType? meal, bool quickMode = true]) async {
    final m = meal ?? defaultMealForNow();
    final outcome = await Navigator.of(context).push<AnalyzeOutcome>(
      MaterialPageRoute(
        builder: (_) => AnalyzeScreen(
          mode: AnalyzeMode.describe,
          quickMode: quickMode,
          day: _day,
          meal: m,
        ),
      ),
    );
    if (outcome == AnalyzeOutcome.savedAndSnapNext && mounted) {
      await _capture(ImageSource.camera, m, quickMode: true);
    }
  }

  Future<void> _manual(MealType meal) async {
    await Navigator.of(context).push<AnalyzeOutcome>(
      MaterialPageRoute(
        builder: (_) => AnalyzeScreen(
          mode: AnalyzeMode.manual,
          day: _day,
          meal: meal,
        ),
      ),
    );
  }

  Future<void> _addRecent(MealType meal) async {
    final recent = await AppDatabase.instance.recentFoods();
    if (!mounted) return;
    final picked = await showModalBottomSheet<FoodEntry>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => recent.isEmpty
          ? SizedBox(height: 180, child: Center(child: Text(ctx.t('noData'))))
          : ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    ctx.t('recentFoods'),
                    style: Theme.of(ctx)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                ),
                for (final r in recent)
                  Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: IconBadge(
                        icon: Icons.history_rounded,
                        color: Theme.of(ctx).colorScheme.primary,
                        size: 38,
                      ),
                      title: Text(
                        r.name,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle:
                          Text('${fmt0(r.grams)} g • ${fmt0(r.calories)} kcal'),
                      trailing: const Icon(Icons.add_circle_outline_rounded),
                      onTap: () => Navigator.pop(ctx, r),
                    ),
                  ),
              ],
            ),
    );
    if (picked == null) return;
    final now = DateTime.now();
    await AppDatabase.instance.upsertFood(
      FoodEntry(
        id: const Uuid().v4(),
        date: dayKey(_day),
        time: now.millisecondsSinceEpoch,
        meal: meal,
        name: picked.name,
        grams: picked.grams,
        calories: picked.calories,
        protein: picked.protein,
        carbs: picked.carbs,
        fat: picked.fat,
        micros: picked.micros,
        updatedAt: now.millisecondsSinceEpoch,
      ),
    );
    if (mounted) await context.read<AppState>().dataChanged();
  }

  void _showAddSheet([MealType? meal]) {
    final m = meal ?? defaultMealForNow();
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  '${ctx.t('addFood')} • ${ctx.t(m.name)}',
                  style: Theme.of(ctx)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
              ListTile(
                leading: const IconBadge(
                  icon: Icons.flash_on_rounded,
                  color: Color(0xFF10B981),
                ),
                title: Text(
                  ctx.t('quickSnap'),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(ctx.t('quickSnapSub')),
                onTap: () {
                  Navigator.pop(ctx);
                  _capture(ImageSource.camera, m, quickMode: true);
                },
              ),
              ListTile(
                leading: const IconBadge(
                  icon: Icons.photo_library_rounded,
                  color: Color(0xFF0EA5E9),
                ),
                title: Text(
                  ctx.t('fromGallery'),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _capture(ImageSource.gallery, m, quickMode: true);
                },
              ),
              ListTile(
                leading: const IconBadge(
                  icon: Icons.auto_awesome_rounded,
                  color: kAiViolet,
                ),
                title: Text(
                  ctx.t('describeFood'),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(ctx.t('describeFoodSub')),
                onTap: () {
                  Navigator.pop(ctx);
                  _describe(m, true);
                },
              ),
              ListTile(
                leading: const IconBadge(
                  icon: Icons.history_rounded,
                  color: Color(0xFFF59E0B),
                ),
                title: Text(
                  ctx.t('recentFoods'),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _addRecent(m);
                },
              ),
              ListTile(
                leading: const IconBadge(
                  icon: Icons.edit_note_rounded,
                  color: Color(0xFF64748B),
                ),
                title: Text(
                  ctx.t('manualEntry'),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _manual(m);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _delete(FoodEntry e) async {
    final state = context.read<AppState>();
    final messenger = ScaffoldMessenger.of(context);
    final msg = context.tRead('deleted');
    final undo = context.tRead('undo');
    await AppDatabase.instance.deleteFood(e);
    await state.dataChanged();
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          content: Text('$msg: ${e.name}'),
          action: SnackBarAction(
            label: undo,
            onPressed: () async {
              e.deleted = false;
              e.updatedAt = DateTime.now().millisecondsSinceEpoch;
              await AppDatabase.instance.upsertFood(e);
              await state.dataChanged();
            },
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final cs = Theme.of(context).colorScheme;
    if (state.revision != _loadedRevision || _loadedDay != dayKey(_day)) {
      _loadedRevision = state.revision;
      _loadedDay = dayKey(_day);
      WidgetsBinding.instance.addPostFrameCallback((_) => _load());
    }
    final totals = Totals();
    for (final e in _entries) {
      totals.add(e);
    }
    final goal = state.dailyGoal;
    final macros = state.macros;
    final isToday = dayKey(_day) == dayKey(DateTime.now());

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                gradient: heroGradient(context),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.local_fire_department_rounded,
                color: Colors.white,
                size: 20,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                state.profile?.name.isNotEmpty == true
                    ? '${context.t('appName')} • ${state.profile!.name}'
                    : context.t('appName'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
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
                  InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: _pickDay,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 6,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.calendar_today_rounded,
                            size: 14,
                            color: cs.primary,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            _dayLabel(context),
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                              color: cs.onSurface,
                            ),
                          ),
                        ],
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
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () =>
            _capture(ImageSource.camera, defaultMealForNow(), quickMode: true),
        icon: const Icon(Icons.photo_camera_rounded),
        label: Text(
          context.t('quickSnap'),
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
          children: [
            // Hero Gradient Dashboard Card
            Container(
              decoration: BoxDecoration(
                gradient: heroGradient(context),
                borderRadius: BorderRadius.circular(28),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF10B981).withValues(alpha: 0.24),
                    blurRadius: 20,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 20),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _heroMetric(
                    icon: Icons.restaurant_rounded,
                    label: context.t('eaten'),
                    value: fmt0(totals.calories),
                  ),
                  CalorieRing(eaten: totals.calories, goal: goal, onHero: true),
                  _heroMetric(
                    icon: Icons.flag_rounded,
                    label: context.t('goal'),
                    value: '$goal',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            // 3 Vivid Macro Cards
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
            const SizedBox(height: 10),
            _TodayMicroCard(
              totals: totals,
              goal: goal,
              onTap: widget.onOpenNutrition,
            ),
            const SizedBox(height: 12),
            // Direct 1-Tap Quick Action Bar: Instant Camera + Gallery pill + Describe AI
            Row(
              children: [
                Expanded(
                  flex: 6,
                  child: _QuickAiButton(
                    gradient: heroGradient(context),
                    icon: Icons.photo_camera_rounded,
                    title: context.t('quickSnap'),
                    subtitle: context.t('quickSnapSub'),
                    onTap: () => _capture(
                      ImageSource.camera,
                      defaultMealForNow(),
                      quickMode: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Tooltip(
                  message: context.t('fromGallery'),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: () => _capture(
                        ImageSource.gallery,
                        defaultMealForNow(),
                        quickMode: true,
                      ),
                      child: Ink(
                        width: 52,
                        height: 68,
                        decoration: BoxDecoration(
                          color: cs.surfaceContainerHighest
                              .withValues(alpha: 0.65),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: cs.outlineVariant.withValues(alpha: 0.4),
                          ),
                        ),
                        child: Icon(
                          Icons.photo_library_rounded,
                          color: cs.primary,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 5,
                  child: _QuickAiButton(
                    gradient: kAiGradient,
                    icon: Icons.auto_awesome_rounded,
                    title: context.t('describeFood'),
                    subtitle: context.t('describeFoodSub'),
                    onTap: () => _describe(null, true),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            for (final meal in MealType.values) _mealSection(context, meal),
          ],
        ),
      ),
    );
  }

  Widget _heroMetric({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.18),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: Colors.white, size: 18),
        ),
        const SizedBox(height: 6),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
          ),
        ),
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.82),
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _mealSection(BuildContext context, MealType meal) {
    final cs = Theme.of(context).colorScheme;
    final accent = mealColor(meal);
    final items = _entries.where((e) => e.meal == meal).toList();
    final kcal = items.fold<double>(0, (s, e) => s + e.calories);

    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Card(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 10, 10),
              child: Row(
                children: [
                  IconBadge(icon: mealIcon(meal), color: accent, size: 42),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.t(meal.name),
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${fmt0(kcal)} kcal',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: kcal > 0 ? accent : cs.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: context.t('quickSnap'),
                    onPressed: () =>
                        _capture(ImageSource.camera, meal, quickMode: true),
                    icon: Icon(Icons.photo_camera_outlined, color: accent),
                  ),
                  IconButton.filledTonal(
                    onPressed: () => _showAddSheet(meal),
                    style: IconButton.styleFrom(
                      backgroundColor: accent.withValues(alpha: 0.14),
                      foregroundColor: accent,
                    ),
                    icon: const Icon(Icons.add_rounded),
                  ),
                ],
              ),
            ),
            if (items.isNotEmpty)
              Divider(
                height: 1,
                color: cs.outlineVariant.withValues(alpha: 0.3),
              ),
            for (final e in items)
              Dismissible(
                key: ValueKey(e.id),
                direction: DismissDirection.endToStart,
                background: Container(
                  alignment: Alignment.centerRight,
                  padding: const EdgeInsets.only(right: 24),
                  decoration: BoxDecoration(
                    color: cs.errorContainer,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(
                    Icons.delete_outline_rounded,
                    color: cs.onErrorContainer,
                  ),
                ),
                onDismissed: (_) => _delete(e),
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () async {
                    final changed = await showFoodEntryEditor(context, e);
                    if (changed == true && context.mounted) {
                      await context.read<AppState>().dataChanged();
                    }
                  },
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                    child: Row(
                      children: [
                        _thumb(e, accent),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                e.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14.5,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Wrap(
                                spacing: 5,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    '${fmt0(e.grams)}g',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: cs.onSurfaceVariant,
                                    ),
                                  ),
                                  MacroPill(
                                    text: 'P ${fmt0(e.protein)}',
                                    color: kProteinColor,
                                  ),
                                  MacroPill(
                                    text: 'C ${fmt0(e.carbs)}',
                                    color: kCarbsColor,
                                  ),
                                  MacroPill(
                                    text: 'F ${fmt0(e.fat)}',
                                    color: kFatColor,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: cs.surfaceContainerHighest
                                .withValues(alpha: 0.55),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            children: [
                              Text(
                                fmt0(e.calories),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14,
                                ),
                              ),
                              Text(
                                'kcal',
                                style: TextStyle(
                                  fontSize: 10,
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
              ),
            if (items.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    context.t('noFood'),
                    style: TextStyle(
                      fontSize: 12.5,
                      color: cs.onSurfaceVariant.withValues(alpha: 0.8),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _thumb(FoodEntry e, Color accent) {
    if (e.imagePath != null && File(e.imagePath!).existsSync()) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Image.file(
          File(e.imagePath!),
          width: 48,
          height: 48,
          fit: BoxFit.cover,
          cacheWidth: 144,
        ),
      );
    }
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(14),
      ),
      alignment: Alignment.center,
      child: Text(
        e.name.isEmpty ? '?' : e.name.characters.first.toUpperCase(),
        style: TextStyle(
          fontWeight: FontWeight.w800,
          fontSize: 18,
          color: accent,
        ),
      ),
    );
  }
}

class _QuickAiButton extends StatelessWidget {
  final LinearGradient gradient;
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _QuickAiButton({
    required this.gradient,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Ink(
          height: 68,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            gradient: gradient,
            borderRadius: BorderRadius.circular(22),
            boxShadow: [
              BoxShadow(
                color: gradient.colors.first.withValues(alpha: 0.22),
                blurRadius: 12,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: Colors.white, size: 20),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 13.5,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.85),
                        fontSize: 10.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TodayMicroCard extends StatelessWidget {
  final Totals totals;
  final int goal;
  final VoidCallback? onTap;

  const _TodayMicroCard({
    required this.totals,
    required this.goal,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final cs = Theme.of(context).colorScheme;
    final lang = state.languageCode;
    final report = DietAdvisor.analyze(
      totals: totals,
      profile: state.profile,
      calorieGoal: goal,
      macroGoals: state.macros,
      lang: lang,
    );

    final fiberSpec = nutrientSpecByKey('fiber')!;
    final sugarSpec = nutrientSpecByKey('sugar')!;
    final sodiumSpec = nutrientSpecByKey('sodium')!;
    final fiberTarget = fiberSpec.targetFor(state.profile, goal);
    final sugarTarget = sugarSpec.targetFor(state.profile, goal);
    final sodiumTarget = sodiumSpec.targetFor(state.profile, goal);

    final topGaps = report.gaps.take(3).map((g) => g.label).join(', ');
    final topFoods = <String>{
      for (final g in report.gaps.take(2))
        if (g.foods.isNotEmpty) g.foods.first.title(lang),
    }.join(', ');

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const IconBadge(
                    icon: Icons.spa_rounded,
                    color: Color(0xFF10B981),
                    size: 36,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      context.t('todayMicroCardTitle'),
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14.5,
                      ),
                    ),
                  ),
                  if (totals.calories > 0)
                    MacroPill(
                      text: '${report.score}/100',
                      color: const Color(0xFF10B981),
                    ),
                  const SizedBox(width: 4),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 20,
                    color: cs.onSurfaceVariant,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  MacroPill(
                    text:
                        '${fiberSpec.label(lang)}: ${fmt1(totals.micro('fiber'))}/${fmt0(fiberTarget)}g',
                    color: fiberSpec.color,
                  ),
                  MacroPill(
                    text:
                        '${sugarSpec.label(lang)}: ${fmt0(totals.micro('sugar'))}/${fmt0(sugarTarget)}g',
                    color: totals.micro('sugar') > sugarTarget
                        ? cs.error
                        : sugarSpec.color,
                  ),
                  MacroPill(
                    text:
                        '${sodiumSpec.label(lang)}: ${fmt0(totals.micro('sodium'))}/${fmt0(sodiumTarget)}mg',
                    color: totals.micro('sodium') > sodiumTarget
                        ? cs.error
                        : sodiumSpec.color,
                  ),
                ],
              ),
              if (totals.calories > 0 &&
                  (report.warnings.isNotEmpty || report.gaps.isNotEmpty)) ...[
                const SizedBox(height: 8),
                if (report.warnings.isNotEmpty)
                  Text(
                    context.t('watchLimitHint', {
                      'list': report.warnings
                          .map((w) => w.nutrientLabel)
                          .join(', '),
                    }),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: cs.error,
                    ),
                  ),
                if (topGaps.isNotEmpty)
                  Text(
                    '${context.t('needMoreHint', {'list': topGaps})}'
                    '${topFoods.isNotEmpty ? ' • ${context.t('tryEatingHint', {'foods': topFoods})}' : ''}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: cs.onSurfaceVariant,
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
