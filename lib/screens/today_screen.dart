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
      MealType.breakfast => Icons.free_breakfast_outlined,
      MealType.lunch => Icons.lunch_dining_outlined,
      MealType.dinner => Icons.dinner_dining_outlined,
      MealType.snack => Icons.cookie_outlined,
    };

class TodayScreen extends StatefulWidget {
  const TodayScreen({super.key});

  @override
  State<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends State<TodayScreen> {
  DateTime _day = DateTime.now();
  List<FoodEntry> _entries = [];
  int _loadedRevision = -1;
  String _loadedDay = '';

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

  Future<void> _capture(ImageSource source, MealType meal) async {
    final picker = ImagePicker();
    final XFile? x = await picker.pickImage(
      source: source,
      maxWidth: 1280,
      maxHeight: 1280,
      imageQuality: 80,
    );
    if (x == null || !mounted) return;
    // Copy into app storage so the photo stays with the diary entry.
    final dir = Directory(p.join((await getApplicationDocumentsDirectory()).path, 'photos'));
    await dir.create(recursive: true);
    final dest = p.join(dir.path, '${const Uuid().v4()}.jpg');
    await File(x.path).copy(dest);
    if (!mounted) return;
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => AnalyzeScreen(imagePath: dest, day: _day, meal: meal),
    ));
  }

  Future<void> _manual(MealType meal) async {
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => AnalyzeScreen(day: _day, meal: meal),
    ));
  }

  Future<void> _addRecent(MealType meal) async {
    final recent = await AppDatabase.instance.recentFoods();
    if (!mounted) return;
    final picked = await showModalBottomSheet<FoodEntry>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => recent.isEmpty
          ? SizedBox(height: 160, child: Center(child: Text(ctx.t('noData'))))
          : ListView(
              shrinkWrap: true,
              children: [
                for (final r in recent)
                  ListTile(
                    leading: const Icon(Icons.history),
                    title: Text(r.name),
                    subtitle: Text('${fmt0(r.grams)} g • ${fmt0(r.calories)} kcal'),
                    onTap: () => Navigator.pop(ctx, r),
                  ),
              ],
            ),
    );
    if (picked == null) return;
    final now = DateTime.now();
    await AppDatabase.instance.upsertFood(FoodEntry(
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
      updatedAt: now.millisecondsSinceEpoch,
    ));
    if (mounted) await context.read<AppState>().dataChanged();
  }

  void _showAddSheet([MealType? meal]) {
    final m = meal ?? defaultMealForNow();
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text('${ctx.t('addFood')} • ${ctx.t(m.name)}',
                  style: Theme.of(ctx).textTheme.titleMedium),
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera),
              title: Text(ctx.t('takePhoto')),
              onTap: () {
                Navigator.pop(ctx);
                _capture(ImageSource.camera, m);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: Text(ctx.t('fromGallery')),
              onTap: () {
                Navigator.pop(ctx);
                _capture(ImageSource.gallery, m);
              },
            ),
            ListTile(
              leading: const Icon(Icons.history),
              title: Text(ctx.t('recentFoods')),
              onTap: () {
                Navigator.pop(ctx);
                _addRecent(m);
              },
            ),
            ListTile(
              leading: const Icon(Icons.edit_note),
              title: Text(ctx.t('manualEntry')),
              onTap: () {
                Navigator.pop(ctx);
                _manual(m);
              },
            ),
            const SizedBox(height: 8),
          ],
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
      ..showSnackBar(SnackBar(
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
      ));
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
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
        title: Text(state.profile?.name.isNotEmpty == true
            ? '${context.t('appName')} • ${state.profile!.name}'
            : context.t('appName')),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddSheet(),
        icon: const Icon(Icons.photo_camera),
        label: Text(context.t('addFood')),
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(onPressed: () => _shiftDay(-1), icon: const Icon(Icons.chevron_left)),
                TextButton.icon(
                  onPressed: _pickDay,
                  icon: const Icon(Icons.calendar_today, size: 18),
                  label: Text(_dayLabel(context)),
                ),
                IconButton(
                    onPressed: isToday ? null : () => _shiftDay(1),
                    icon: const Icon(Icons.chevron_right)),
              ],
            ),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        StatTile(
                            label: context.t('eaten'),
                            value: fmt0(totals.calories),
                            icon: Icons.restaurant),
                        CalorieRing(eaten: totals.calories, goal: goal),
                        StatTile(
                            label: context.t('goal'),
                            value: '$goal',
                            icon: Icons.flag_outlined),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                            child: MacroBar(
                                label: context.t('protein'),
                                value: totals.protein,
                                goal: macros.protein,
                                color: kProteinColor)),
                        const SizedBox(width: 12),
                        Expanded(
                            child: MacroBar(
                                label: context.t('carbs'),
                                value: totals.carbs,
                                goal: macros.carbs,
                                color: kCarbsColor)),
                        const SizedBox(width: 12),
                        Expanded(
                            child: MacroBar(
                                label: context.t('fat'),
                                value: totals.fat,
                                goal: macros.fat,
                                color: kFatColor)),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            for (final meal in MealType.values) _mealSection(context, meal),
          ],
        ),
      ),
    );
  }

  Widget _mealSection(BuildContext context, MealType meal) {
    final items = _entries.where((e) => e.meal == meal).toList();
    final kcal = items.fold<double>(0, (s, e) => s + e.calories);
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Card(
        child: Column(
          children: [
            ListTile(
              leading: Icon(mealIcon(meal)),
              title: Text(context.t(meal.name),
                  style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text('${fmt0(kcal)} kcal'),
              trailing: IconButton.filledTonal(
                onPressed: () => _showAddSheet(meal),
                icon: const Icon(Icons.add),
              ),
            ),
            for (final e in items)
              Dismissible(
                key: ValueKey(e.id),
                direction: DismissDirection.endToStart,
                background: Container(
                  alignment: Alignment.centerRight,
                  padding: const EdgeInsets.only(right: 24),
                  color: Theme.of(context).colorScheme.errorContainer,
                  child: const Icon(Icons.delete_outline),
                ),
                onDismissed: (_) => _delete(e),
                child: ListTile(
                  leading: _thumb(e),
                  title: Text(e.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: Text(
                      '${fmt0(e.grams)} g • ${context.t('protein')} ${fmt0(e.protein)} • ${context.t('carbs')} ${fmt0(e.carbs)} • ${context.t('fat')} ${fmt0(e.fat)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                  trailing: Text('${fmt0(e.calories)}\nkcal',
                      textAlign: TextAlign.right,
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  onTap: () async {
                    final changed = await showFoodEntryEditor(context, e);
                    if (changed == true && context.mounted) {
                      await context.read<AppState>().dataChanged();
                    }
                  },
                ),
              ),
            if (items.isEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(context.t('noFood'),
                    style: Theme.of(context).textTheme.bodySmall),
              ),
          ],
        ),
      ),
    );
  }

  Widget _thumb(FoodEntry e) {
    if (e.imagePath != null && File(e.imagePath!).existsSync()) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Image.file(File(e.imagePath!), width: 44, height: 44, fit: BoxFit.cover,
            cacheWidth: 132),
      );
    }
    return CircleAvatar(
      backgroundColor: Theme.of(context).colorScheme.primaryContainer,
      child: Text(e.name.isEmpty ? '?' : e.name.characters.first.toUpperCase()),
    );
  }
}
