import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../db.dart';
import '../l10n.dart';
import '../models.dart';
import '../state.dart';
import '../utils/nutrition.dart';
import '../widgets/common.dart';

/// Profile & goals form. Used for onboarding and from Settings.
class ProfileScreen extends StatefulWidget {
  final bool onboarding;
  const ProfileScreen({super.key, this.onboarding = false});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _form = GlobalKey<FormState>();
  late UserProfile _p;
  late final TextEditingController _name, _birth, _height, _weight, _target, _custom;
  late final TextEditingController _pp, _cp, _fp;

  @override
  void initState() {
    super.initState();
    final state = context.read<AppState>();
    _p = state.profile?.copy() ?? UserProfile();
    _name = TextEditingController(text: _p.name);
    _birth = TextEditingController(text: '${_p.birthYear}');
    _height = TextEditingController(text: fmt1(_p.heightCm));
    _weight = TextEditingController(
        text: fmt1(widget.onboarding ? _p.startWeightKg : state.currentWeight));
    _target = TextEditingController(text: fmt1(_p.targetWeightKg));
    _custom = TextEditingController(text: _p.customCalories?.toString() ?? '');
    _pp = TextEditingController(text: '${_p.proteinPct}');
    _cp = TextEditingController(text: '${_p.carbsPct}');
    _fp = TextEditingController(text: '${_p.fatPct}');
  }

  @override
  void dispose() {
    for (final c in [_name, _birth, _height, _weight, _target, _custom, _pp, _cp, _fp]) {
      c.dispose();
    }
    super.dispose();
  }

  /// Read form values into _p (best effort, for live preview).
  void _sync() {
    _p
      ..name = _name.text.trim()
      ..birthYear = int.tryParse(_birth.text) ?? _p.birthYear
      ..heightCm = parseNum(_height.text) ?? _p.heightCm
      ..targetWeightKg = parseNum(_target.text) ?? _p.targetWeightKg
      ..customCalories = int.tryParse(_custom.text.trim())
      ..proteinPct = int.tryParse(_pp.text) ?? _p.proteinPct
      ..carbsPct = int.tryParse(_cp.text) ?? _p.carbsPct
      ..fatPct = int.tryParse(_fp.text) ?? _p.fatPct;
  }

  double get _weightValue => parseNum(_weight.text) ?? 70;

  Future<void> _save() async {
    _sync();
    if (!_form.currentState!.validate()) return;
    if (_p.proteinPct + _p.carbsPct + _p.fatPct != 100) {
      showSnack(context, context.tRead('macroSumError'), error: true);
      return;
    }
    final state = context.read<AppState>();
    final w = _weightValue;
    if (widget.onboarding) _p.startWeightKg = w;
    // Log today's weight if it changed.
    final today = dayKey(DateTime.now());
    final existing = await AppDatabase.instance.weightForDay(today);
    if (widget.onboarding || (state.latestWeight ?? -1) != w) {
      await AppDatabase.instance.upsertWeight(WeightLog(
        id: existing?.id ?? const Uuid().v4(),
        date: today,
        weightKg: w,
        updatedAt: DateTime.now().millisecondsSinceEpoch,
      ));
    }
    await state.saveProfile(_p);
    await state.dataChanged();
    if (!mounted) return;
    if (!widget.onboarding) {
      showSnack(context, context.tRead('saved'));
      Navigator.of(context).pop();
    }
  }

  String? _numValidator(String? v, double min, double max) {
    final n = parseNum(v ?? '');
    if (n == null || n < min || n > max) return context.tRead('invalid');
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    _sync();
    final w = _weightValue;
    final b = bmr(_p, w), t = tdee(_p, w), g = calorieGoal(_p, w);

    return Scaffold(
      appBar: AppBar(
        title: Text(context.t(widget.onboarding ? 'welcome' : 'profile')),
        actions: [
          if (widget.onboarding)
            TextButton(
              onPressed: () => state.setLanguage(state.languageCode == 'vi' ? 'en' : 'vi'),
              child: Text(state.languageCode == 'vi' ? 'English' : 'Tiếng Việt'),
            ),
        ],
      ),
      body: Form(
        key: _form,
        onChanged: () => setState(() {}),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (widget.onboarding) ...[
              Text(context.t('welcomeSub'), style: Theme.of(context).textTheme.bodyLarge),
              const SizedBox(height: 16),
            ],
            TextFormField(
              controller: _name,
              decoration: InputDecoration(labelText: context.t('name')),
            ),
            const SizedBox(height: 12),
            Text(context.t('gender'), style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 6),
            SegmentedButton<Gender>(
              segments: [
                ButtonSegment(value: Gender.male, label: Text(context.t('male')), icon: const Icon(Icons.male)),
                ButtonSegment(value: Gender.female, label: Text(context.t('female')), icon: const Icon(Icons.female)),
              ],
              selected: {_p.gender},
              onSelectionChanged: (s) => setState(() => _p.gender = s.first),
            ),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: TextFormField(
                  controller: _birth,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(labelText: context.t('birthYear')),
                  validator: (v) =>
                      _numValidator(v, 1920, DateTime.now().year - 10.0),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextFormField(
                  controller: _height,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(labelText: context.t('height')),
                  validator: (v) => _numValidator(v, 100, 250),
                ),
              ),
            ]),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: TextFormField(
                  controller: _weight,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(labelText: context.t('weightKg')),
                  validator: (v) => _numValidator(v, 20, 400),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextFormField(
                  controller: _target,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                      labelText: '${context.t('targetWeight')} (kg)'),
                  validator: (v) => _numValidator(v, 20, 400),
                ),
              ),
            ]),
            const SizedBox(height: 12),
            DropdownButtonFormField<ActivityLevel>(
              initialValue: _p.activity,
              isExpanded: true,
              decoration: InputDecoration(labelText: context.t('activity')),
              items: [
                for (final a in ActivityLevel.values)
                  DropdownMenuItem(value: a, child: Text(context.t(a.name))),
              ],
              onChanged: (v) => setState(() => _p.activity = v!),
            ),
            const SizedBox(height: 12),
            Text(context.t('goalType'), style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 6),
            SegmentedButton<Goal>(
              segments: [
                for (final gl in Goal.values)
                  ButtonSegment(value: gl, label: Text(context.t(gl.name))),
              ],
              selected: {_p.goal},
              onSelectionChanged: (s) => setState(() => _p.goal = s.first),
            ),
            if (_p.goal != Goal.maintain) ...[
              const SizedBox(height: 12),
              Text(context.t('weeklyRate'), style: Theme.of(context).textTheme.labelLarge),
              Wrap(
                spacing: 8,
                children: [
                  for (final r in [0.25, 0.5, 0.75, 1.0])
                    ChoiceChip(
                      label: Text('${fmt1(r)} kg'),
                      selected: _p.weeklyRate == r,
                      onSelected: (_) => setState(() => _p.weeklyRate = r),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 12),
            TextFormField(
              controller: _custom,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: context.t('customCalories')),
            ),
            const SizedBox(height: 12),
            Text(context.t('macroSplit'), style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 6),
            Row(children: [
              for (final (c, k) in [(_pp, 'protein'), (_cp, 'carbs'), (_fp, 'fat')]) ...[
                Expanded(
                  child: TextFormField(
                    controller: c,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(labelText: context.t(k), suffixText: '%'),
                  ),
                ),
                if (k != 'fat') const SizedBox(width: 8),
              ],
            ]),
            const SizedBox(height: 16),
            Card(
              color: Theme.of(context).colorScheme.primaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(context.t('calcResult'),
                        style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 8),
                    _row(context.t('bmr'), '${fmt0(b)} kcal'),
                    _row(context.t('tdee'), '${fmt0(t)} kcal'),
                    _row(context.t('bmi'), fmt1(bmi(w, _p.heightCm))),
                    const Divider(),
                    _row(context.t('dailyGoal'), '$g kcal', bold: true),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _save,
              icon: Icon(widget.onboarding ? Icons.arrow_forward : Icons.check),
              label: Text(context.t(widget.onboarding ? 'start' : 'save')),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(String a, String b, {bool bold = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(children: [
          Expanded(child: Text(a)),
          Text(b, style: TextStyle(fontWeight: bold ? FontWeight.bold : FontWeight.w500, fontSize: bold ? 18 : null)),
        ]),
      );
}
