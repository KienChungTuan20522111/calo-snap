import 'dart:async';
import 'dart:io';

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

enum AnalyzeMode { photo, describe, manual }

enum AnalyzeOutcome { saved, savedAndSnapNext }

/// Editable draft of one food item (AI-detected or manual).
class _ItemDraft {
  final name = TextEditingController();
  final grams = TextEditingController();
  final kcal = TextEditingController();
  final protein = TextEditingController();
  final carbs = TextEditingController();
  final fat = TextEditingController();
  final Map<String, TextEditingController> microCtrls = {
    for (final s in kNutrientSpecs) s.key: TextEditingController(),
  };
  double confidence;

  final DetectedFood base;
  double _lastGrams = 0;
  double itemScale = 1.0;

  _ItemDraft(this.base) : confidence = base.confidence {
    name.text = base.name;
    applyFactor(1);
  }

  String _fmtMicro(NutrientSpec s, double v) {
    if (v <= 0) return '';
    return s.decimals > 0 ? fmt1(v) : fmt0(v);
  }

  void applyFactor(double f) {
    itemScale = f;
    grams.text = fmt0(base.grams * f);
    kcal.text = fmt0(base.calories * f);
    protein.text = fmt1(base.protein * f);
    carbs.text = fmt1(base.carbs * f);
    fat.text = fmt1(base.fat * f);
    for (final s in kNutrientSpecs) {
      final raw = (base.micros[s.key] ?? 0) * f;
      microCtrls[s.key]!.text = _fmtMicro(s, raw);
    }
    _lastGrams = base.grams * f;
  }

  void nudgeScale(double delta) {
    final next = (itemScale + delta).clamp(0.25, 4.0);
    applyFactor(next);
  }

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
    for (final s in kNutrientSpecs) {
      final cur = parseNum(microCtrls[s.key]!.text) ?? 0;
      if (cur > 0) {
        microCtrls[s.key]!.text = _fmtMicro(s, cur * r);
      }
    }
    _lastGrams = g;
  }

  double get kcalValue => parseNum(kcal.text) ?? 0;
  double get gramsValue => parseNum(grams.text) ?? 0;
  double get proteinValue => parseNum(protein.text) ?? 0;
  double get carbsValue => parseNum(carbs.text) ?? 0;
  double get fatValue => parseNum(fat.text) ?? 0;
  double microValue(String key) => parseNum(microCtrls[key]?.text ?? '') ?? 0;

  Map<String, double> get microsMap {
    final out = <String, double>{};
    for (final s in kNutrientSpecs) {
      final v = microValue(s.key);
      if (v > 0) out[s.key] = v;
    }
    return out;
  }

  void dispose() {
    for (final c in [
      name,
      grams,
      kcal,
      protein,
      carbs,
      fat,
      ...microCtrls.values,
    ]) {
      c.dispose();
    }
  }
}

class AnalyzeScreen extends StatefulWidget {
  final AnalyzeMode mode;
  final bool quickMode;
  final String? imagePath;
  final DateTime day;
  final MealType meal;

  const AnalyzeScreen({
    super.key,
    this.mode = AnalyzeMode.manual,
    this.quickMode = false,
    this.imagePath,
    required this.day,
    required this.meal,
  });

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
  late bool _showDetails = !widget.quickMode;

  Timer? _autoSaveTimer;
  int _countdownSec = 0;

  bool get _hasImage => widget.imagePath != null;
  bool get _isDescribe => widget.mode == AnalyzeMode.describe && !_hasImage;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_hasImage && context.read<AppState>().geminiApiKey.isNotEmpty) {
        _analyze();
      } else if (widget.mode == AnalyzeMode.manual && !_hasImage) {
        setState(() {
          _showDetails = true;
          _items.add(_ItemDraft(DetectedFood(name: '')));
        });
      }
    });
  }

  @override
  void dispose() {
    _cancelCountdown();
    _hint.dispose();
    for (final i in _items) {
      i.dispose();
    }
    super.dispose();
  }

  void _cancelCountdown() {
    _autoSaveTimer?.cancel();
    _autoSaveTimer = null;
    if (_countdownSec != 0 && mounted) {
      setState(() => _countdownSec = 0);
    }
  }

  void _startCountdownIfEnabled() {
    _cancelCountdown();
    if (!mounted) return;
    final state = context.read<AppState>();
    if (!widget.quickMode || !state.quickAutoSave || _items.isEmpty) return;
    setState(() => _countdownSec = 5);
    _autoSaveTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_countdownSec <= 1) {
        t.cancel();
        _autoSaveTimer = null;
        setState(() => _countdownSec = 0);
        _save(AnalyzeOutcome.saved);
      } else {
        setState(() => _countdownSec--);
      }
    });
  }

  Future<void> _analyze() async {
    _cancelCountdown();
    final state = context.read<AppState>();
    if (state.geminiApiKey.isEmpty) {
      setState(() => _error = context.tRead('noApiKey'));
      return;
    }
    if (!_hasImage && _hint.text.trim().isEmpty) {
      showSnack(context, context.tRead('enterDescriptionFirst'), error: true);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final svc =
          GeminiService(apiKey: state.geminiApiKey, model: state.geminiModel);
      final List<DetectedFood> result;
      if (_hasImage) {
        final bytes = await File(widget.imagePath!).readAsBytes();
        result = await svc.analyzeImage(
          bytes,
          lang: state.languageCode,
          hint: _hint.text,
        );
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
        if (widget.quickMode && result.isNotEmpty) {
          _showDetails = false;
        }
        if (result.isEmpty) _error = context.tRead('noFoodDetected');
      });
      if (result.isNotEmpty) {
        _startCountdownIfEnabled();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = '${context.tRead('analyzeFailed')}: $e');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _setFactor(double f) {
    _cancelCountdown();
    setState(() {
      _factor = f;
      for (final i in _items) {
        i.applyFactor(f);
      }
    });
  }

  Future<void> _save(AnalyzeOutcome outcome) async {
    _cancelCountdown();
    final valid = _items.where((i) => i.name.text.trim().isNotEmpty).toList();
    if (valid.isEmpty) {
      showSnack(context, context.tRead('required'), error: true);
      return;
    }
    final state = context.read<AppState>();
    final now = DateTime.now();
    final time = DateTime(
      widget.day.year,
      widget.day.month,
      widget.day.day,
      now.hour,
      now.minute,
      now.second,
    ).millisecondsSinceEpoch;
    for (var k = 0; k < valid.length; k++) {
      final i = valid[k];
      await AppDatabase.instance.upsertFood(
        FoodEntry(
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
          micros: i.microsMap,
          imagePath: widget.imagePath,
          note: _hint.text.trim().isEmpty ? null : _hint.text.trim(),
          updatedAt: now.millisecondsSinceEpoch,
        ),
      );
    }
    await state.dataChanged();
    if (!mounted) return;
    showSnack(context, context.tRead('saved'));
    Navigator.of(context).pop(outcome);
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final cs = Theme.of(context).colorScheme;
    final total = _items.fold<double>(0, (s, i) => s + i.kcalValue);
    final noKey = state.geminiApiKey.isEmpty;
    final titleKey = _hasImage
        ? (widget.quickMode ? 'quickConfirmTitle' : 'detectedItems')
        : (_isDescribe ? 'describeTitle' : 'manualEntry');
    final showQuickCard =
        !_loading && _items.isNotEmpty && (_hasImage || _isDescribe);

    return Scaffold(
      appBar: AppBar(title: Text(context.t(titleKey))),
      bottomNavigationBar: showQuickCard
          ? null
          : Container(
              decoration: BoxDecoration(
                color: Theme.of(context).cardTheme.color,
                border: Border(
                  top: BorderSide(
                    color: cs.outlineVariant.withValues(alpha: 0.35),
                  ),
                ),
              ),
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              context.t('total'),
                              style: TextStyle(
                                fontSize: 12,
                                color: cs.onSurfaceVariant,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              '${fmt0(total)} kcal',
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w900,
                                letterSpacing: -0.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      FilledButton.icon(
                        onPressed: _loading || _items.isEmpty
                            ? null
                            : () => _save(AnalyzeOutcome.saved),
                        icon: const Icon(Icons.check_rounded),
                        label: Text(context.t('save')),
                      ),
                    ],
                  ),
                ),
              ),
            ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
        children: [
          if (_hasImage)
            ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: SizedBox(
                height: showQuickCard ? 175 : 220,
                width: double.infinity,
                child: Image.file(File(widget.imagePath!), fit: BoxFit.cover),
              ),
            ),
          if (_hasImage) const SizedBox(height: 12),
          SegmentedButton<MealType>(
            showSelectedIcon: false,
            segments: [
              for (final m in MealType.values)
                ButtonSegment(
                  value: m,
                  label: Text(context.t(m.name), maxLines: 1),
                ),
            ],
            selected: {_meal},
            onSelectionChanged: (s) {
              _cancelCountdown();
              setState(() => _meal = s.first);
            },
          ),
          const SizedBox(height: 12),
          if (noKey && (_hasImage || _isDescribe))
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Card(
                color: cs.tertiaryContainer,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.key_rounded,
                            color: cs.onTertiaryContainer,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              context.t('noApiKey'),
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: cs.onTertiaryContainer,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Align(
                        alignment: Alignment.centerRight,
                        child: FilledButton.tonal(
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) =>
                                  const SettingsScreen(standalone: true),
                            ),
                          ),
                          child: Text(context.t('goSettings')),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          if (_isDescribe && (_items.isEmpty || _showDetails))
            _buildDescribeBox(context, noKey),
          if (_loading)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 40),
              child: Column(
                children: [
                  const CircularProgressIndicator(),
                  const SizedBox(height: 14),
                  Text(
                    context.t('analyzing'),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
          if (_error != null && !_loading)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Card(
                color: cs.errorContainer,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Icon(
                        Icons.error_outline_rounded,
                        color: cs.onErrorContainer,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _error!,
                          style: TextStyle(color: cs.onErrorContainer),
                        ),
                      ),
                      if (!noKey)
                        TextButton(
                          onPressed: _analyze,
                          child: Text(context.t('retry')),
                        ),
                    ],
                  ),
                ),
              ),
            ),

          // 1-Tap Quick Confirm Card!
          if (showQuickCard) _buildQuickConfirmCard(context, total),

          if (!_loading && _items.isNotEmpty && _showDetails) ...[
            if (_hasImage && !noKey) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _hint,
                      onTap: _cancelCountdown,
                      decoration: InputDecoration(
                        labelText: context.t('hintForAi'),
                        prefixIcon: const Icon(Icons.auto_awesome_rounded),
                      ),
                      onSubmitted: (_) => _analyze(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    tooltip: context.t('reanalyze'),
                    onPressed: _loading ? null : _analyze,
                    icon: const Icon(Icons.refresh_rounded),
                  ),
                ],
              ),
            ],
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _autoScale,
              onChanged: (v) {
                _cancelCountdown();
                setState(() => _autoScale = v);
              },
              title: Text(
                context.t('autoScale'),
                style:
                    const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              ),
            ),
            for (var k = 0; k < _items.length; k++) _itemCard(context, k),
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: OutlinedButton.icon(
                onPressed: () {
                  _cancelCountdown();
                  setState(
                    () => _items.add(_ItemDraft(DetectedFood(name: ''))),
                  );
                },
                icon: const Icon(Icons.add_rounded),
                label: Text(context.t('addItem')),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildQuickConfirmCard(BuildContext context, double total) {
    final cs = Theme.of(context).colorScheme;
    final totalP = _items.fold<double>(0, (s, i) => s + i.proteinValue);
    final totalC = _items.fold<double>(0, (s, i) => s + i.carbsValue);
    final totalF = _items.fold<double>(0, (s, i) => s + i.fatValue);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_countdownSec > 0)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: _cancelCountdown,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: cs.primaryContainer,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.3,
                            value: _countdownSec / 5,
                            color: cs.onPrimaryContainer,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            context.t(
                              'autoSaveCountdown',
                              {'s': _countdownSec},
                            ),
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 12.5,
                              color: cs.onPrimaryContainer,
                            ),
                          ),
                        ),
                        Icon(
                          Icons.pause_circle_outline_rounded,
                          size: 18,
                          color: cs.onPrimaryContainer,
                        ),
                      ],
                    ),
                  ),
                ),
              ),

            // Detected items compact summary with instant -/+ 25% steppers
            for (var k = 0; k < _items.length; k++) ...[
              if (k > 0)
                Divider(
                  height: 14,
                  color: cs.outlineVariant.withValues(alpha: 0.35),
                ),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _items[k].name.text,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 5,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              '${fmt0(_items[k].gramsValue)}g',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: cs.onSurfaceVariant,
                              ),
                            ),
                            MacroPill(
                              text: 'P ${fmt0(_items[k].proteinValue)}',
                              color: kProteinColor,
                            ),
                            MacroPill(
                              text: 'C ${fmt0(_items[k].carbsValue)}',
                              color: kCarbsColor,
                            ),
                            MacroPill(
                              text: 'F ${fmt0(_items[k].fatValue)}',
                              color: kFatColor,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: () {
                      _cancelCountdown();
                      setState(() => _items[k].nudgeScale(-0.25));
                    },
                    icon: const Icon(Icons.remove_circle_outline_rounded,
                        size: 20),
                  ),
                  Text(
                    '${fmt0(_items[k].kcalValue)}\nkcal',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 13.5,
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: () {
                      _cancelCountdown();
                      setState(() => _items[k].nudgeScale(0.25));
                    },
                    icon:
                        const Icon(Icons.add_circle_outline_rounded, size: 20),
                  ),
                ],
              ),
            ],

            const SizedBox(height: 12),
            // Quick portion chips
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final f in [0.5, 0.75, 1.0, 1.25, 1.5, 2.0])
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        visualDensity: VisualDensity.compact,
                        label: Text('×${fmt1(f)}'),
                        selected: _factor == f,
                        onSelected: (_) => _setFactor(f),
                      ),
                    ),
                ],
              ),
            ),

            const SizedBox(height: 12),
            // Total macros summary bar
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: cs.surfaceContainerHighest.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '${context.t('total')}: ${fmt0(total)} kcal',
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 16,
                    ),
                  ),
                  Wrap(
                    spacing: 5,
                    children: [
                      MacroPill(
                        text: 'P ${fmt0(totalP)}g',
                        color: kProteinColor,
                      ),
                      MacroPill(
                        text: 'C ${fmt0(totalC)}g',
                        color: kCarbsColor,
                      ),
                      MacroPill(
                        text: 'F ${fmt0(totalF)}g',
                        color: kFatColor,
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 14),
            // Big thumb-friendly 1-Tap Quick Confirm button!
            SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton.icon(
                onPressed: () => _save(AnalyzeOutcome.saved),
                icon: const Icon(Icons.bolt_rounded, size: 22),
                label: Text(
                  context.t('quickConfirmBtn', {'kcal': fmt0(total)}),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _save(AnalyzeOutcome.savedAndSnapNext),
                    icon: const Icon(Icons.photo_camera_rounded, size: 18),
                    label: Text(context.t('saveAndSnapNext')),
                  ),
                ),
                const SizedBox(width: 8),
                TextButton.icon(
                  onPressed: () {
                    _cancelCountdown();
                    setState(() => _showDetails = !_showDetails);
                  },
                  icon: Icon(
                    _showDetails
                        ? Icons.expand_less_rounded
                        : Icons.tune_rounded,
                    size: 18,
                  ),
                  label: Text(
                    context.t(_showDetails ? 'hideDetails' : 'editDetails'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDescribeBox(BuildContext context, bool noKey) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const IconBadge(
                    icon: Icons.auto_awesome_rounded,
                    color: kAiViolet,
                    size: 38,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.t('describeTitle'),
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15.5,
                          ),
                        ),
                        Text(
                          context.t('describeHelper'),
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
              TextField(
                controller: _hint,
                autofocus: _items.isEmpty,
                minLines: 3,
                maxLines: 5,
                onTap: _cancelCountdown,
                textInputAction: TextInputAction.newline,
                decoration: InputDecoration(
                  hintText: context.t('describeHint'),
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                context.t('quickExamples'),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: cs.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final key in ['ex1', 'ex2', 'ex3', 'ex4'])
                    ActionChip(
                      visualDensity: VisualDensity.compact,
                      avatar: const Icon(
                        Icons.add_circle_outline_rounded,
                        size: 15,
                        color: kAiViolet,
                      ),
                      label: Text(
                        context.t(key),
                        style: const TextStyle(fontSize: 12),
                      ),
                      onPressed: () {
                        _cancelCountdown();
                        final sample = context.tRead(key);
                        setState(() {
                          _hint.text = _hint.text.trim().isEmpty
                              ? sample
                              : '${_hint.text.trim()}, $sample';
                          _hint.selection = TextSelection.collapsed(
                            offset: _hint.text.length,
                          );
                        });
                      },
                    ),
                ],
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _loading || noKey ? null : _analyze,
                  style: FilledButton.styleFrom(
                    backgroundColor: kAiViolet,
                    foregroundColor: Colors.white,
                  ),
                  icon: const Icon(Icons.auto_awesome_rounded),
                  label: Text(
                    context.t(_items.isEmpty ? 'calcCaloAi' : 'reanalyze'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _numField(
    TextEditingController c,
    String label, {
    VoidCallback? onChanged,
  }) =>
      Expanded(
        child: TextField(
          controller: c,
          onTap: _cancelCountdown,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(labelText: label),
          onChanged: (_) {
            _cancelCountdown();
            onChanged?.call();
            setState(() {});
          },
        ),
      );

  Widget _itemCard(BuildContext context, int k) {
    final i = _items[k];
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: i.name,
                      onTap: _cancelCountdown,
                      onChanged: (_) => setState(() {}),
                      decoration:
                          InputDecoration(labelText: context.t('foodName')),
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton(
                    onPressed: () {
                      _cancelCountdown();
                      setState(() {
                        _items.removeAt(k).dispose();
                      });
                    },
                    icon: Icon(Icons.delete_outline_rounded, color: cs.error),
                  ),
                ],
              ),
              if (i.confidence > 0)
                Align(
                  alignment: Alignment.centerLeft,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: MacroPill(
                      text:
                          '${context.t('confidence')}: ${(i.confidence * 100).round()}%',
                      color: cs.primary,
                    ),
                  ),
                ),
              const SizedBox(height: 10),
              Row(
                children: [
                  _numField(
                    i.grams,
                    context.t('grams'),
                    onChanged: _autoScale ? i.onGramsChanged : null,
                  ),
                  const SizedBox(width: 8),
                  _numField(i.kcal, context.t('calories')),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  _numField(i.protein, context.t('proteinG')),
                  const SizedBox(width: 8),
                  _numField(i.carbs, context.t('carbsG')),
                  const SizedBox(width: 8),
                  _numField(i.fat, context.t('fatG')),
                ],
              ),
              const SizedBox(height: 6),
              _MicrosExpansionEditor(
                draft: i,
                onInteract: () {
                  _cancelCountdown();
                  setState(() {});
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MicrosExpansionEditor extends StatelessWidget {
  final _ItemDraft draft;
  final VoidCallback? onInteract;

  const _MicrosExpansionEditor({required this.draft, this.onInteract});

  @override
  Widget build(BuildContext context) {
    final lang = context.watch<AppState>().languageCode;
    final populated = draft.microsMap.length;
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsets.only(top: 6, bottom: 4),
        leading: const Icon(
          Icons.spa_outlined,
          size: 19,
          color: Color(0xFF10B981),
        ),
        title: Text(
          context.t('microsEditorTitle', {'n': populated}),
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
        ),
        children: [
          for (var idx = 0; idx < kNutrientSpecs.length; idx += 3)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  for (var j = 0; j < 3; j++) ...[
                    if (j > 0) const SizedBox(width: 8),
                    if (idx + j < kNutrientSpecs.length)
                      Expanded(
                        child: Builder(
                          builder: (_) {
                            final spec = kNutrientSpecs[idx + j];
                            return TextField(
                              controller: draft.microCtrls[spec.key],
                              onTap: onInteract,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                decimal: true,
                              ),
                              style: const TextStyle(fontSize: 13),
                              decoration: InputDecoration(
                                isDense: true,
                                labelText:
                                    '${spec.label(lang)} (${spec.unit})',
                              ),
                              onChanged: (_) => onInteract?.call(),
                            );
                          },
                        ),
                      )
                    else
                      const Expanded(child: SizedBox()),
                  ],
                ],
              ),
            ),
        ],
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
  late final _draft = _ItemDraft(
    DetectedFood(
      name: widget.entry.name,
      grams: widget.entry.grams,
      calories: widget.entry.calories,
      protein: widget.entry.protein,
      carbs: widget.entry.carbs,
      fat: widget.entry.fat,
      micros: widget.entry.micros,
    ),
  );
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
      ..micros = _draft.microsMap
      ..meal = _meal
      ..updatedAt = DateTime.now().millisecondsSinceEpoch;
    await AppDatabase.instance.upsertFood(e);
    if (mounted) Navigator.pop(context, true);
  }

  Future<void> _delete() async {
    await AppDatabase.instance.deleteFood(widget.entry);
    if (mounted) Navigator.pop(context, true);
  }

  Widget _num(
    TextEditingController c,
    String label, {
    VoidCallback? onChanged,
  }) =>
      Expanded(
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
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              context.t('editFood'),
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            if (img != null && File(img).existsSync())
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: Image.file(
                    File(img),
                    height: 160,
                    width: double.infinity,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
            SegmentedButton<MealType>(
              showSelectedIcon: false,
              segments: [
                for (final m in MealType.values)
                  ButtonSegment(
                    value: m,
                    label: Text(context.t(m.name), maxLines: 1),
                  ),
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
            Row(
              children: [
                _num(
                  _draft.grams,
                  context.t('grams'),
                  onChanged: _autoScale
                      ? () {
                          _draft.onGramsChanged();
                          setState(() {});
                        }
                      : null,
                ),
                const SizedBox(width: 8),
                _num(_draft.kcal, context.t('calories')),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                _num(_draft.protein, context.t('proteinG')),
                const SizedBox(width: 8),
                _num(_draft.carbs, context.t('carbsG')),
                const SizedBox(width: 8),
                _num(_draft.fat, context.t('fatG')),
              ],
            ),
            const SizedBox(height: 6),
            _MicrosExpansionEditor(
              draft: _draft,
              onInteract: () => setState(() {}),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                TextButton.icon(
                  onPressed: _delete,
                  icon: const Icon(Icons.delete_outline_rounded),
                  label: Text(context.t('delete')),
                  style: TextButton.styleFrom(
                    foregroundColor: Theme.of(context).colorScheme.error,
                  ),
                ),
                const Spacer(),
                FilledButton(
                  onPressed: _save,
                  child: Text(context.t('saveShort')),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
