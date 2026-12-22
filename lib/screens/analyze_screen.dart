import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../db.dart';
import '../l10n.dart';
import '../models.dart';
import '../services/gemini_service.dart';
import '../state.dart';
import '../widgets/common.dart';
import 'settings_screen.dart';

/// Editable draft of one food item (AI-detected or manual).
class _ItemDraft {
  final name = TextEditingController();
  final grams = TextEditingController();
  final kcal = TextEditingController();
  final protein = TextEditingController();
  final carbs = TextEditingController();
  final fat = TextEditingController();
  double confidence;

  /// Original AI estimate (for portion multiplier).
  final DetectedFood base;
  double _lastGrams = 0;

  _ItemDraft(this.base) : confidence = base.confidence {
    name.text = base.name;
    applyFactor(1);
  }

  void applyFactor(double f) {
    grams.text = fmt0(base.grams * f);
    kcal.text = fmt0(base.calories * f);
    protein.text = fmt1(base.protein * f);
    carbs.text = fmt1(base.carbs * f);
    fat.text = fmt1(base.fat * f);
    _lastGrams = base.grams * f;
  }

  /// Scale nutrients proportionally when the weight changes.
  void onGramsChanged() {
    final g = parseNum(grams.text);
    if (g == null || g <= 0 || _lastGrams <= 0) {
      if (g != null && g > 0) _lastGrams = g;
      return;
    }
    final r = g / _lastGrams;
    kcal.text = fmt0((parseNum(kcal.text) ?? 0) * r);
    protein.text = fmt1((parseNum(protein.text) ?? 0) * r);
    carbs.text = fmt1((parseNum(carbs.text) ?? 0) * r);
    fat.text = fmt1((parseNum(fat.text) ?? 0) * r);
    _lastGrams = g;
  }

  double get kcalValue => parseNum(kcal.text) ?? 0;

  void dispose() {
    for (final c in [name, grams, kcal, protein, carbs, fat]) {
      c.dispose();
    }
  }
}

class AnalyzeScreen extends StatefulWidget {
  final String? imagePath;
  final DateTime day;
  final MealType meal;
  const AnalyzeScreen({super.key, this.imagePath, required this.day, required this.meal});

  @override
  State<AnalyzeScreen> createState() => _AnalyzeScreenState();
}

class _AnalyzeScreenState extends State<AnalyzeScreen> {
  final _hint = TextEditingController();
  final List<_ItemDraft> _items = [];
  late MealType _meal = widget.meal;
  bool _loading = false;
  String? _error;
  double _factor = 1;
  bool _autoScale = true;

  bool get _hasImage => widget.imagePath != null;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_hasImage && context.read<AppState>().geminiApiKey.isNotEmpty) {
        _analyze();
      } else if (!_hasImage) {
        setState(() => _items.add(_ItemDraft(DetectedFood(name: ''))));
      }
    });
  }

  @override
  void dispose() {
    _hint.dispose();
    for (final i in _items) {
      i.dispose();
    }
    super.dispose();
  }

  Future<void> _analyze() async {
    final state = context.read<AppState>();
    if (state.geminiApiKey.isEmpty) {
      setState(() => _error = context.tRead('noApiKey'));
      return;
    }
    if (!_hasImage && _hint.text.trim().isEmpty) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final svc = GeminiService(apiKey: state.geminiApiKey, model: state.geminiModel);
      final List<DetectedFood> result;
      if (_hasImage) {
        final bytes = await File(widget.imagePath!).readAsBytes();
        result = await svc.analyzeImage(bytes, lang: state.languageCode, hint: _hint.text);
      } else {
        result = await svc.analyzeText(_hint.text, lang: state.languageCode);
      }
      if (!mounted) return;
      setState(() {
        for (final i in _items) {
          i.dispose();
        }
        _items
          ..clear()
          ..addAll(result.map(_ItemDraft.new));
        _factor = 1;
        if (result.isEmpty) _error = context.tRead('noFoodDetected');
      });
    } catch (e) {
      if (mounted) setState(() => _error = '${context.tRead('analyzeFailed')}: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _setFactor(double f) {
    setState(() {
      _factor = f;
      for (final i in _items) {
        i.applyFactor(f);
      }
    });
  }

  Future<void> _save() async {
    final valid = _items.where((i) => i.name.text.trim().isNotEmpty).toList();
    if (valid.isEmpty) {
      showSnack(context, context.tRead('required'), error: true);
      return;
    }
    final state = context.read<AppState>();
    final now = DateTime.now();
    final time = DateTime(widget.day.year, widget.day.month, widget.day.day, now.hour,
            now.minute, now.second)
        .millisecondsSinceEpoch;
    for (var k = 0; k < valid.length; k++) {
      final i = valid[k];
      await AppDatabase.instance.upsertFood(FoodEntry(
        id: const Uuid().v4(),
        date: dayKey(widget.day),
        time: time + k,
        meal: _meal,
        name: i.name.text.trim(),
        grams: parseNum(i.grams.text) ?? 0,
        calories: parseNum(i.kcal.text) ?? 0,
        protein: parseNum(i.protein.text) ?? 0,
        carbs: parseNum(i.carbs.text) ?? 0,
        fat: parseNum(i.fat.text) ?? 0,
        imagePath: widget.imagePath,
        note: _hint.text.trim().isEmpty ? null : _hint.text.trim(),
        updatedAt: now.millisecondsSinceEpoch,
      ));
    }
    await state.dataChanged();
    if (!mounted) return;
    showSnack(context, context.tRead('saved'));
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final total = _items.fold<double>(0, (s, i) => s + i.kcalValue);
    final noKey = state.geminiApiKey.isEmpty;
    return Scaffold(
      appBar: AppBar(title: Text(context.t(_hasImage ? 'detectedItems' : 'manualEntry'))),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Row(
            children: [
              Expanded(
                child: Text('${context.t('total')}: ${fmt0(total)} kcal',
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.bold)),
              ),
              FilledButton.icon(
                onPressed: _loading || _items.isEmpty ? null : _save,
                icon: const Icon(Icons.check),
                label: Text(context.t('save')),
              ),
            ],
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_hasImage)
            ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: AspectRatio(
                aspectRatio: 4 / 3,
                child: Image.file(File(widget.imagePath!), fit: BoxFit.cover),
              ),
            ),
          const SizedBox(height: 12),
          SegmentedButton<MealType>(
            showSelectedIcon: false,
            segments: [
              for (final m in MealType.values)
                ButtonSegment(value: m, label: Text(context.t(m.name), maxLines: 1)),
            ],
            selected: {_meal},
            onSelectionChanged: (s) => setState(() => _meal = s.first),
          ),
          const SizedBox(height: 12),
          if (noKey)
            Card(
              color: Theme.of(context).colorScheme.tertiaryContainer,
              child: ListTile(
                leading: const Icon(Icons.key),
                title: Text(context.t('noApiKey')),
                trailing: TextButton(
                  onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const SettingsScreen(standalone: true))),
                  child: Text(context.t('goSettings')),
                ),
              ),
            ),
          if (!noKey)
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _hint,
                    decoration: InputDecoration(
                      labelText: context.t('hintForAi'),
                      prefixIcon: const Icon(Icons.auto_awesome),
                    ),
                    onSubmitted: (_) => _analyze(),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  tooltip: context.t('reanalyze'),
                  onPressed: _loading ? null : _analyze,
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
          if (_loading)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 32),
              child: Column(children: [
                const CircularProgressIndicator(),
                const SizedBox(height: 12),
                Text(context.t('analyzing')),
              ]),
            ),
          if (_error != null && !_loading)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Card(
                color: Theme.of(context).colorScheme.errorContainer,
                child: ListTile(
                  leading: const Icon(Icons.error_outline),
                  title: Text(_error!),
                  trailing: noKey
                      ? null
                      : TextButton(onPressed: _analyze, child: Text(context.t('retry'))),
                ),
              ),
            ),
          if (!_loading && _items.isNotEmpty) ...[
            if (_hasImage) ...[
              const SizedBox(height: 8),
              Text(context.t('aiNote'), style: Theme.of(context).textTheme.bodySmall),
              SectionTitle(context.t('portion')),
              Wrap(
                spacing: 8,
                children: [
                  for (final f in [0.5, 0.75, 1.0, 1.25, 1.5, 2.0])
                    ChoiceChip(
                      label: Text('×${fmt1(f)}'),
                      selected: _factor == f,
                      onSelected: (_) => _setFactor(f),
                    ),
                ],
              ),
            ],
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _autoScale,
              onChanged: (v) => setState(() => _autoScale = v),
              title: Text(context.t('autoScale')),
            ),
            for (var k = 0; k < _items.length; k++) _itemCard(context, k),
          ],
          if (!_loading)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: OutlinedButton.icon(
                onPressed: () =>
                    setState(() => _items.add(_ItemDraft(DetectedFood(name: '')))),
                icon: const Icon(Icons.add),
                label: Text(context.t('addItem')),
              ),
            ),
        ],
      ),
    );
  }

  Widget _numField(TextEditingController c, String label, {VoidCallback? onChanged}) =>
      Expanded(
        child: TextField(
          controller: c,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(labelText: label),
          onChanged: (_) {
            onChanged?.call();
            setState(() {});
          },
        ),
      );

  Widget _itemCard(BuildContext context, int k) {
    final i = _items[k];
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: i.name,
                      decoration: InputDecoration(labelText: context.t('foodName')),
                    ),
                  ),
                  IconButton(
                    onPressed: () => setState(() {
                      _items.removeAt(k).dispose();
                    }),
                    icon: const Icon(Icons.delete_outline),
                  ),
                ],
              ),
              if (i.confidence > 0)
                Align(
                  alignment: Alignment.centerLeft,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                        '${context.t('confidence')}: ${(i.confidence * 100).round()}%',
                        style: Theme.of(context).textTheme.bodySmall),
                  ),
                ),
              const SizedBox(height: 10),
              Row(children: [
                _numField(i.grams, context.t('grams'),
                    onChanged: _autoScale ? i.onGramsChanged : null),
                const SizedBox(width: 8),
                _numField(i.kcal, context.t('calories')),
              ]),
              const SizedBox(height: 10),
              Row(children: [
                _numField(i.protein, context.t('proteinG')),
                const SizedBox(width: 8),
                _numField(i.carbs, context.t('carbsG')),
                const SizedBox(width: 8),
                _numField(i.fat, context.t('fatG')),
              ]),
            ],
          ),
        ),
      ),
    );
  }
}

/// Bottom sheet to edit/delete an existing diary entry. Returns true if changed.
Future<bool?> showFoodEntryEditor(BuildContext context, FoodEntry e) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => _FoodEntryEditor(entry: e),
  );
}

class _FoodEntryEditor extends StatefulWidget {
  final FoodEntry entry;
  const _FoodEntryEditor({required this.entry});

  @override
  State<_FoodEntryEditor> createState() => _FoodEntryEditorState();
}

class _FoodEntryEditorState extends State<_FoodEntryEditor> {
  late final _draft = _ItemDraft(DetectedFood(
    name: widget.entry.name,
    grams: widget.entry.grams,
    calories: widget.entry.calories,
    protein: widget.entry.protein,
    carbs: widget.entry.carbs,
    fat: widget.entry.fat,
  ));
  late MealType _meal = widget.entry.meal;
  bool _autoScale = true;

  @override
  void dispose() {
    _draft.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_draft.name.text.trim().isEmpty) return;
    final e = widget.entry
      ..name = _draft.name.text.trim()
      ..grams = parseNum(_draft.grams.text) ?? 0
      ..calories = parseNum(_draft.kcal.text) ?? 0
      ..protein = parseNum(_draft.protein.text) ?? 0
      ..carbs = parseNum(_draft.carbs.text) ?? 0
      ..fat = parseNum(_draft.fat.text) ?? 0
      ..meal = _meal
      ..updatedAt = DateTime.now().millisecondsSinceEpoch;
    await AppDatabase.instance.upsertFood(e);
    if (mounted) Navigator.pop(context, true);
  }

  Future<void> _delete() async {
    await AppDatabase.instance.deleteFood(widget.entry);
    if (mounted) Navigator.pop(context, true);
  }

  Widget _num(TextEditingController c, String label, {VoidCallback? onChanged}) => Expanded(
        child: TextField(
          controller: c,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(labelText: label),
          onChanged: (_) => onChanged?.call(),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final img = widget.entry.imagePath;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.of(context).viewInsets.bottom + 16),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(context.t('editFood'), style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 12),
            if (img != null && File(img).existsSync())
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Image.file(File(img), height: 160, width: double.infinity, fit: BoxFit.cover),
                ),
              ),
            SegmentedButton<MealType>(
              showSelectedIcon: false,
              segments: [
                for (final m in MealType.values)
                  ButtonSegment(value: m, label: Text(context.t(m.name), maxLines: 1)),
              ],
              selected: {_meal},
              onSelectionChanged: (s) => setState(() => _meal = s.first),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _draft.name,
              decoration: InputDecoration(labelText: context.t('foodName')),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _autoScale,
              onChanged: (v) => setState(() => _autoScale = v),
              title: Text(context.t('autoScale')),
            ),
            Row(children: [
              _num(_draft.grams, context.t('grams'),
                  onChanged: _autoScale ? _draft.onGramsChanged : null),
              const SizedBox(width: 8),
              _num(_draft.kcal, context.t('calories')),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              _num(_draft.protein, context.t('proteinG')),
              const SizedBox(width: 8),
              _num(_draft.carbs, context.t('carbsG')),
              const SizedBox(width: 8),
              _num(_draft.fat, context.t('fatG')),
            ]),
            const SizedBox(height: 16),
            Row(
              children: [
                TextButton.icon(
                  onPressed: _delete,
                  icon: const Icon(Icons.delete_outline),
                  label: Text(context.t('delete')),
                  style: TextButton.styleFrom(
                      foregroundColor: Theme.of(context).colorScheme.error),
                ),
                const Spacer(),
                FilledButton(onPressed: _save, child: Text(context.t('save'))),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
