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
  late final TextEditingController _name,
      _birth,
      _height,
      _weight,
      _target,
      _custom;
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
      text: fmt1(widget.onboarding ? _p.startWeightKg : state.currentWeight),
    );
    _target = TextEditingController(text: fmt1(_p.targetWeightKg));
    _custom = TextEditingController(text: _p.customCalories?.toString() ?? '');
    _pp = TextEditingController(text: '${_p.proteinPct}');
    _cp = TextEditingController(text: '${_p.carbsPct}');
    _fp = TextEditingController(text: '${_p.fatPct}');
  }

  @override
  void dispose() {
    for (final c in [
      _name,
      _birth,
      _height,
      _weight,
      _target,
      _custom,
      _pp,
      _cp,
      _fp
    ]) {
      c.dispose();
    }
    super.dispose();
  }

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
    final today = dayKey(DateTime.now());
    final existing = await AppDatabase.instance.weightForDay(today);
    if (widget.onboarding || (state.latestWeight ?? -1) != w) {
      await AppDatabase.instance.upsertWeight(
        WeightLog(
          id: existing?.id ?? const Uuid().v4(),
          date: today,
          weightKg: w,
          updatedAt: DateTime.now().millisecondsSinceEpoch,
        ),
      );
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
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: TextButton.icon(
                onPressed: () =>
                    state.setLanguage(state.languageCode == 'vi' ? 'en' : 'vi'),
                icon: const Icon(Icons.language_rounded, size: 18),
                label:
                    Text(state.languageCode == 'vi' ? 'English' : 'Tiếng Việt'),
              ),
            ),
        ],
      ),
      body: Form(
        key: _form,
        onChanged: () => setState(() {}),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            if (widget.onboarding) ...[
              Text(
                context.t('welcomeSub'),
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
              ),
              const SizedBox(height: 14),
            ],
            // Live Hero Calculation Banner
            Container(
              decoration: BoxDecoration(
                gradient: heroGradient(context),
                borderRadius: BorderRadius.circular(26),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF10B981).withValues(alpha: 0.22),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.t('calcResult'),
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.85),
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        '$g',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 36,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -1,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'kcal / ${context.t('date').toLowerCase()}',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.9),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _metricChip('BMR', '${fmt0(b)} kcal'),
                      _metricChip('TDEE', '${fmt0(t)} kcal'),
                      _metricChip('BMI', fmt1(bmi(w, _p.heightCm))),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextFormField(
                      controller: _name,
                      decoration: InputDecoration(
                        labelText: context.t('name'),
                        prefixIcon: const Icon(Icons.person_outline_rounded),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      context.t('gender'),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 6),
                    SizedBox(
                      width: double.infinity,
                      child: SegmentedButton<Gender>(
                        segments: [
                          ButtonSegment(
                            value: Gender.male,
                            label: Text(context.t('male')),
                            icon: const Icon(Icons.male_rounded),
                          ),
                          ButtonSegment(
                            value: Gender.female,
                            label: Text(context.t('female')),
                            icon: const Icon(Icons.female_rounded),
                          ),
                        ],
                        selected: {_p.gender},
                        onSelectionChanged: (s) =>
                            setState(() => _p.gender = s.first),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _birth,
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                              labelText: context.t('birthYear'),
                            ),
                            validator: (v) => _numValidator(
                              v,
                              1920,
                              DateTime.now().year - 10.0,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: _height,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration:
                                InputDecoration(labelText: context.t('height')),
                            validator: (v) => _numValidator(v, 100, 250),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _weight,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: InputDecoration(
                              labelText: context.t('weightKg'),
                            ),
                            validator: (v) => _numValidator(v, 20, 400),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: _target,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: InputDecoration(
                              labelText: '${context.t('targetWeight')} (kg)',
                            ),
                            validator: (v) => _numValidator(v, 20, 400),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    DropdownButtonFormField<ActivityLevel>(
                      initialValue: _p.activity,
                      isExpanded: true,
                      decoration:
                          InputDecoration(labelText: context.t('activity')),
                      items: [
                        for (final a in ActivityLevel.values)
                          DropdownMenuItem(
                            value: a,
                            child: Text(context.t(a.name)),
                          ),
                      ],
                      onChanged: (v) => setState(() => _p.activity = v!),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      context.t('goalType'),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 6),
                    SizedBox(
                      width: double.infinity,
                      child: SegmentedButton<Goal>(
                        showSelectedIcon: false,
                        segments: [
                          for (final gl in Goal.values)
                            ButtonSegment(
                              value: gl,
                              label: Text(context.t(gl.name)),
                            ),
                        ],
                        selected: {_p.goal},
                        onSelectionChanged: (s) =>
                            setState(() => _p.goal = s.first),
                      ),
                    ),
                    if (_p.goal != Goal.maintain) ...[
                      const SizedBox(height: 14),
                      Text(
                        context.t('weeklyRate'),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        children: [
                          for (final r in [0.25, 0.5, 0.75, 1.0])
                            ChoiceChip(
                              label: Text('${fmt1(r)} kg'),
                              selected: _p.weeklyRate == r,
                              onSelected: (_) =>
                                  setState(() => _p.weeklyRate = r),
                            ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _custom,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: context.t('customCalories'),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      context.t('macroSplit'),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        for (final (c, k) in [
                          (_pp, 'protein'),
                          (_cp, 'carbs'),
                          (_fp, 'fat')
                        ]) ...[
                          Expanded(
                            child: TextFormField(
                              controller: c,
                              keyboardType: TextInputType.number,
                              decoration: InputDecoration(
                                labelText: context.t(k),
                                suffixText: '%',
                              ),
                            ),
                          ),
                          if (k != 'fat') const SizedBox(width: 8),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: _save,
              icon: Icon(
                widget.onboarding
                    ? Icons.arrow_forward_rounded
                    : Icons.check_rounded,
              ),
              label: Text(
                context.t(widget.onboarding ? 'start' : 'saveShort'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _metricChip(String label, String value) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
                fontSize: 13.5,
              ),
            ),
            Text(
              label,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.8),
                fontSize: 11,
              ),
            ),
          ],
        ),
      );
}
