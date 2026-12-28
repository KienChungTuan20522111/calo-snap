import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../models.dart';
import 'nutrition.dart';

enum NutrientGroup { extendedMacro, mineral, vitamin }

/// Whether the daily target is a recommended minimum (RDA/AI) or an upper limit.
enum NutrientGoalType { minimum, maximum }

enum NutrientStatus {
  /// Minimum goal: < 70% of target.
  low,

  /// Minimum goal: 70%..99% of target.
  near,

  /// Minimum goal: >= 100% of target.
  met,

  /// Maximum limit: <= 80% of limit.
  safe,

  /// Maximum limit: 81%..100% of limit.
  watch,

  /// Maximum limit: > 100% of limit.
  excess,
}

class NutrientSpec {
  final String key;
  final NutrientGroup group;
  final NutrientGoalType goalType;
  final String unit;
  final int decimals;
  final Color color;
  final IconData icon;
  final Map<String, String> name;
  final Map<String, String> benefit;
  final double Function(UserProfile? p, int kcalGoal) targetFn;

  const NutrientSpec({
    required this.key,
    required this.group,
    required this.goalType,
    required this.unit,
    this.decimals = 0,
    required this.color,
    required this.icon,
    required this.name,
    required this.benefit,
    required this.targetFn,
  });

  String label(String lang) => name[lang] ?? name['en'] ?? key;
  String role(String lang) => benefit[lang] ?? benefit['en'] ?? '';
  double targetFor(UserProfile? p, int kcalGoal) => targetFn(p, kcalGoal);
}

const List<String> kMicroKeys = [
  'fiber',
  'omega3',
  'sugar',
  'satFat',
  'cholesterol',
  'sodium',
  'potassium',
  'calcium',
  'iron',
  'magnesium',
  'zinc',
  'vitA',
  'vitC',
  'vitD',
  'vitB12',
];

bool _isMale(UserProfile? p) => (p?.gender ?? Gender.male) == Gender.male;
int _age(UserProfile? p) => p == null ? 30 : ageOf(p);

final List<NutrientSpec> kNutrientSpecs = [
  // -------- Extended Macros & Upper Limits --------
  NutrientSpec(
    key: 'fiber',
    group: NutrientGroup.extendedMacro,
    goalType: NutrientGoalType.minimum,
    unit: 'g',
    decimals: 1,
    color: const Color(0xFF10B981),
    icon: Icons.eco_rounded,
    name: {'vi': 'Chất xơ', 'en': 'Fiber'},
    benefit: {
      'vi': 'Hỗ trợ tiêu hóa, no lâu, ổn định đường huyết & giảm cholesterol.',
      'en': 'Supports digestion, satiety, steady blood sugar & healthy lipids.'
    },
    targetFn: (p, kcal) =>
        math.max(20.0, (kcal * 14 / 1000).roundToDouble()),
  ),
  NutrientSpec(
    key: 'omega3',
    group: NutrientGroup.extendedMacro,
    goalType: NutrientGoalType.minimum,
    unit: 'g',
    decimals: 1,
    color: const Color(0xFF06B6D4),
    icon: Icons.waves_rounded,
    name: {'vi': 'Omega-3', 'en': 'Omega-3'},
    benefit: {
      'vi': 'Bảo vệ tim mạch, trí não, thị lực và giảm viêm.',
      'en': 'Supports cardiovascular health, brain function & reduces inflammation.'
    },
    targetFn: (p, _) => _isMale(p) ? 1.6 : 1.1,
  ),
  NutrientSpec(
    key: 'sugar',
    group: NutrientGroup.extendedMacro,
    goalType: NutrientGoalType.maximum,
    unit: 'g',
    decimals: 0,
    color: const Color(0xFFEC4899),
    icon: Icons.icecream_rounded,
    name: {'vi': 'Đường', 'en': 'Sugar'},
    benefit: {
      'vi': 'Giới hạn < 10% tổng năng lượng (WHO) để tránh tích mỡ & tăng đường huyết.',
      'en': 'Keep under 10% of total energy (WHO) to prevent fat gain & glucose spikes.'
    },
    targetFn: (_, kcal) => math.max(25.0, (kcal * 0.10 / 4).roundToDouble()),
  ),
  NutrientSpec(
    key: 'satFat',
    group: NutrientGroup.extendedMacro,
    goalType: NutrientGoalType.maximum,
    unit: 'g',
    decimals: 1,
    color: const Color(0xFFF97316),
    icon: Icons.opacity_rounded,
    name: {'vi': 'Béo bão hòa', 'en': 'Saturated fat'},
    benefit: {
      'vi': 'Giới hạn < 10% năng lượng giúp bảo vệ mạch máu và giảm LDL xấu.',
      'en': 'Limit to <10% of calories to protect arteries and lower LDL cholesterol.'
    },
    targetFn: (_, kcal) => math.max(13.0, (kcal * 0.10 / 9).roundToDouble()),
  ),
  NutrientSpec(
    key: 'cholesterol',
    group: NutrientGroup.extendedMacro,
    goalType: NutrientGoalType.maximum,
    unit: 'mg',
    decimals: 0,
    color: const Color(0xFFEF4444),
    icon: Icons.monitor_heart_rounded,
    name: {'vi': 'Cholesterol', 'en': 'Cholesterol'},
    benefit: {
      'vi': 'Giữ dưới 300 mg/ngày để hỗ trợ sức khỏe tim mạch lâu dài.',
      'en': 'Keep below 300 mg/day to support long-term cardiovascular health.'
    },
    targetFn: (_, _) => 300,
  ),

  // -------- Minerals & Electrolytes --------
  NutrientSpec(
    key: 'sodium',
    group: NutrientGroup.mineral,
    goalType: NutrientGoalType.maximum,
    unit: 'mg',
    decimals: 0,
    color: const Color(0xFFF59E0B),
    icon: Icons.grain_rounded,
    name: {'vi': 'Natri (Muối)', 'en': 'Sodium'},
    benefit: {
      'vi': 'WHO khuyến nghị < 2.000 mg Natri (~5g muối)/ngày để ổn định huyết áp & tránh tích nước.',
      'en': 'WHO advises < 2,000 mg/day (~5g salt) for healthy blood pressure & less water retention.'
    },
    targetFn: (_, _) => 2000,
  ),
  NutrientSpec(
    key: 'potassium',
    group: NutrientGroup.mineral,
    goalType: NutrientGoalType.minimum,
    unit: 'mg',
    decimals: 0,
    color: const Color(0xFF14B8A6),
    icon: Icons.bolt_rounded,
    name: {'vi': 'Kali', 'en': 'Potassium'},
    benefit: {
      'vi': 'Cân bằng điện giải, đối kháng Natri hạ huyết áp và chống chuột rút cơ.',
      'en': 'Balances electrolytes, counteracts sodium & prevents muscle cramps.'
    },
    targetFn: (p, _) => _isMale(p) ? 3400 : 2600,
  ),
  NutrientSpec(
    key: 'calcium',
    group: NutrientGroup.mineral,
    goalType: NutrientGoalType.minimum,
    unit: 'mg',
    decimals: 0,
    color: const Color(0xFF3B82F6),
    icon: Icons.accessibility_new_rounded,
    name: {'vi': 'Canxi', 'en': 'Calcium'},
    benefit: {
      'vi': 'Xây dựng xương & răng chắc khỏe, hỗ trợ co cơ và dẫn truyền thần kinh.',
      'en': 'Builds strong bones & teeth, supports muscle contraction & nerve signaling.'
    },
    targetFn: (p, _) => _age(p) > 50 ? 1200 : 1000,
  ),
  NutrientSpec(
    key: 'iron',
    group: NutrientGroup.mineral,
    goalType: NutrientGoalType.minimum,
    unit: 'mg',
    decimals: 1,
    color: const Color(0xFFE11D48),
    icon: Icons.bloodtype_rounded,
    name: {'vi': 'Sắt', 'en': 'Iron'},
    benefit: {
      'vi': 'Tạo hồng cầu vận chuyển oxy, giảm mệt mỏi & hoa mắt.',
      'en': 'Essential for hemoglobin oxygen transport and preventing fatigue.'
    },
    targetFn: (p, _) => (!_isMale(p) && _age(p) <= 50) ? 18 : 8,
  ),
  NutrientSpec(
    key: 'magnesium',
    group: NutrientGroup.mineral,
    goalType: NutrientGoalType.minimum,
    unit: 'mg',
    decimals: 0,
    color: const Color(0xFF8B5CF6),
    icon: Icons.nights_stay_rounded,
    name: {'vi': 'Magie', 'en': 'Magnesium'},
    benefit: {
      'vi': 'Phục hồi cơ bắp, cải thiện giấc ngủ, giảm stress và chuyển hóa năng lượng.',
      'en': 'Aids muscle recovery, sleep quality, stress reduction & energy metabolism.'
    },
    targetFn: (p, _) => _isMale(p) ? 400 : 310,
  ),
  NutrientSpec(
    key: 'zinc',
    group: NutrientGroup.mineral,
    goalType: NutrientGoalType.minimum,
    unit: 'mg',
    decimals: 1,
    color: const Color(0xFF6366F1),
    icon: Icons.shield_rounded,
    name: {'vi': 'Kẽm', 'en': 'Zinc'},
    benefit: {
      'vi': 'Tăng đề kháng miễn dịch, lành vết thương, tốt cho da, tóc & hormone.',
      'en': 'Boosts immunity, wound healing, skin/hair health & hormone synthesis.'
    },
    targetFn: (p, _) => _isMale(p) ? 11 : 8,
  ),

  // -------- Essential Vitamins --------
  NutrientSpec(
    key: 'vitA',
    group: NutrientGroup.vitamin,
    goalType: NutrientGoalType.minimum,
    unit: 'mcg',
    decimals: 0,
    color: const Color(0xFFF97316),
    icon: Icons.visibility_rounded,
    name: {'vi': 'Vitamin A', 'en': 'Vitamin A'},
    benefit: {
      'vi': 'Bảo vệ thị lực, niêm mạc da và hệ miễn dịch.',
      'en': 'Protects vision, skin barrier and immune defense.'
    },
    targetFn: (p, _) => _isMale(p) ? 900 : 700,
  ),
  NutrientSpec(
    key: 'vitC',
    group: NutrientGroup.vitamin,
    goalType: NutrientGoalType.minimum,
    unit: 'mg',
    decimals: 0,
    color: const Color(0xFFEAB308),
    icon: Icons.wb_sunny_rounded,
    name: {'vi': 'Vitamin C', 'en': 'Vitamin C'},
    benefit: {
      'vi': 'Chống oxy hóa, tổng hợp collagen và tăng hấp thu Sắt từ thực vật.',
      'en': 'Antioxidant, builds collagen and boosts plant iron absorption.'
    },
    targetFn: (p, _) => _isMale(p) ? 90 : 75,
  ),
  NutrientSpec(
    key: 'vitD',
    group: NutrientGroup.vitamin,
    goalType: NutrientGoalType.minimum,
    unit: 'mcg',
    decimals: 1,
    color: const Color(0xFFF59E0B),
    icon: Icons.light_mode_rounded,
    name: {'vi': 'Vitamin D', 'en': 'Vitamin D'},
    benefit: {
      'vi': 'Giúp hấp thu Canxi vào xương, tăng miễn dịch và cải thiện tâm trạng.',
      'en': 'Enables calcium absorption for bones, supports immunity & mood.'
    },
    targetFn: (p, _) => _age(p) > 70 ? 20 : 15,
  ),
  NutrientSpec(
    key: 'vitB12',
    group: NutrientGroup.vitamin,
    goalType: NutrientGoalType.minimum,
    unit: 'mcg',
    decimals: 1,
    color: const Color(0xFFEC4899),
    icon: Icons.psychology_rounded,
    name: {'vi': 'Vitamin B12', 'en': 'Vitamin B12'},
    benefit: {
      'vi': 'Thiết yếu cho hệ thần kinh, tạo máu và duy trì sự tỉnh táo.',
      'en': 'Vital for nerve function, red blood cell formation & mental energy.'
    },
    targetFn: (_, _) => 2.4,
  ),
];

NutrientSpec? nutrientSpecByKey(String key) {
  for (final s in kNutrientSpecs) {
    if (s.key == key) return s;
  }
  return null;
}

class NutrientEval {
  final NutrientSpec spec;
  final double value;
  final double target;
  final NutrientStatus status;

  const NutrientEval({
    required this.spec,
    required this.value,
    required this.target,
    required this.status,
  });

  double get ratio => target <= 0 ? 0 : value / target;
  double get remaining => math.max(0, target - value);
  double get excessAmount => math.max(0, value - target);
}

NutrientStatus evaluateStatus(
  NutrientGoalType type,
  double value,
  double target,
) {
  final r = target <= 0 ? 0.0 : value / target;
  if (type == NutrientGoalType.minimum) {
    if (r >= 1.0) return NutrientStatus.met;
    if (r >= 0.70) return NutrientStatus.near;
    return NutrientStatus.low;
  } else {
    if (r > 1.0) return NutrientStatus.excess;
    if (r > 0.80) return NutrientStatus.watch;
    return NutrientStatus.safe;
  }
}

List<NutrientEval> evaluateAllNutrients(
  Totals totals,
  UserProfile? profile,
  int calorieGoal,
) {
  return [
    for (final s in kNutrientSpecs)
      () {
        final v = totals.micro(s.key);
        final t = s.targetFor(profile, calorieGoal);
        return NutrientEval(
          spec: s,
          value: v,
          target: t,
          status: evaluateStatus(s.goalType, v, t),
        );
      }(),
  ];
}

/// Overall 0..100 score reflecting how well beneficial nutrients are met and
/// upper limits are respected.
int computeNutritionScore(
  Totals totals,
  MacroGoals macroGoals,
  List<NutrientEval> evals,
) {
  if (totals.calories <= 0) return 0;
  var sum = 0.0;
  var weights = 0.0;

  // Primary protein (high weight)
  final pRatio = macroGoals.protein <= 0
      ? 1.0
      : (totals.protein / macroGoals.protein).clamp(0.0, 1.0);
  sum += pRatio * 2.0;
  weights += 2.0;

  for (final e in evals) {
    if (e.spec.goalType == NutrientGoalType.minimum) {
      sum += e.ratio.clamp(0.0, 1.0);
      weights += 1.0;
    } else {
      // Full score if <= target, linear penalty if over limit up to 2x.
      final penalty = e.ratio <= 1.0 ? 1.0 : (2.0 - e.ratio).clamp(0.0, 1.0);
      sum += penalty;
      weights += 1.0;
    }
  }
  return weights <= 0 ? 0 : ((sum / weights) * 100).round().clamp(0, 100);
}

/// One curated Vietnamese-friendly food item rich in specific nutrients.
class SuggestedFood {
  final Map<String, String> name;
  final Map<String, String> portion;
  final double grams;
  final double calories;
  final double protein;
  final double carbs;
  final double fat;
  final Map<String, double> micros;
  final List<String> richIn; // e.g. ['protein', 'iron', 'vitB12']

  const SuggestedFood({
    required this.name,
    required this.portion,
    required this.grams,
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fat,
    required this.micros,
    required this.richIn,
  });

  String title(String lang) => name[lang] ?? name['en']!;
  String portionLabel(String lang) => portion[lang] ?? portion['en']!;

  double amountOf(String nutrientKey) {
    if (nutrientKey == 'protein') return protein;
    if (nutrientKey == 'carbs') return carbs;
    if (nutrientKey == 'fat') return fat;
    return micros[nutrientKey] ?? 0;
  }
}

const List<SuggestedFood> kVietnameseSuggestedFoods = [
  SuggestedFood(
    name: {'vi': 'Ức gà áp chảo', 'en': 'Pan-seared chicken breast'},
    portion: {'vi': '150g ức gà nạc', 'en': '150g lean breast'},
    grams: 150,
    calories: 245,
    protein: 46,
    carbs: 0,
    fat: 5.4,
    micros: {
      'cholesterol': 125,
      'sodium': 110,
      'potassium': 380,
      'magnesium': 42,
      'zinc': 1.5,
      'iron': 1.1,
      'vitB12': 0.5,
    },
    richIn: ['protein'],
  ),
  SuggestedFood(
    name: {'vi': 'Trứng gà luộc (2 quả)', 'en': 'Boiled eggs (2)'},
    portion: {'vi': '2 quả (~100g)', 'en': '2 large eggs (~100g)'},
    grams: 100,
    calories: 155,
    protein: 13,
    carbs: 1.1,
    fat: 10.6,
    micros: {
      'satFat': 3.3,
      'cholesterol': 370,
      'sodium': 124,
      'calcium': 50,
      'iron': 1.8,
      'zinc': 1.3,
      'vitA': 160,
      'vitD': 2.2,
      'vitB12': 1.1,
    },
    richIn: ['protein', 'vitD', 'vitB12'],
  ),
  SuggestedFood(
    name: {'vi': 'Đậu phụ trắng / hấp', 'en': 'Steamed firm tofu'},
    portion: {'vi': '2 bìa (~160g)', 'en': '160g serving'},
    grams: 160,
    calories: 145,
    protein: 15.5,
    carbs: 3.5,
    fat: 8,
    micros: {
      'fiber': 1.5,
      'satFat': 1.2,
      'sodium': 20,
      'calcium': 320,
      'iron': 2.7,
      'magnesium': 60,
      'zinc': 1.5,
      'potassium': 240,
      'omega3': 0.5,
    },
    richIn: ['protein', 'calcium', 'iron', 'magnesium'],
  ),
  SuggestedFood(
    name: {'vi': 'Cá hồi / cá thu áp chảo', 'en': 'Seared salmon / mackerel'},
    portion: {'vi': '1 khúc (~120g)', 'en': '120g fillet'},
    grams: 120,
    calories: 240,
    protein: 25,
    carbs: 0,
    fat: 15,
    micros: {
      'satFat': 3.1,
      'cholesterol': 70,
      'omega3': 2.4,
      'sodium': 95,
      'potassium': 460,
      'magnesium': 36,
      'vitD': 13.5,
      'vitB12': 4.2,
    },
    richIn: ['omega3', 'vitD', 'vitB12', 'protein'],
  ),
  SuggestedFood(
    name: {'vi': 'Thịt bò thăn xào / trụng', 'en': 'Lean beef slices'},
    portion: {'vi': '100g thịt bò nạc', 'en': '100g lean beef'},
    grams: 100,
    calories: 185,
    protein: 27,
    carbs: 0,
    fat: 8,
    micros: {
      'satFat': 3.0,
      'cholesterol': 78,
      'sodium': 75,
      'potassium': 330,
      'iron': 2.9,
      'zinc': 5.2,
      'magnesium': 24,
      'vitB12': 2.6,
    },
    richIn: ['iron', 'zinc', 'vitB12', 'protein'],
  ),
  SuggestedFood(
    name: {'vi': 'Rau dền / cải bó xôi luộc', 'en': 'Boiled amaranth / spinach'},
    portion: {'vi': '1 đĩa (~200g)', 'en': '1 plate (~200g)'},
    grams: 200,
    calories: 48,
    protein: 5.2,
    carbs: 7.5,
    fat: 0.6,
    micros: {
      'fiber': 4.6,
      'sodium': 60,
      'potassium': 920,
      'calcium': 260,
      'iron': 5.4,
      'magnesium': 156,
      'vitA': 840,
      'vitC': 56,
    },
    richIn: ['iron', 'magnesium', 'potassium', 'vitA', 'calcium', 'fiber'],
  ),
  SuggestedFood(
    name: {'vi': 'Bông cải xanh hấp', 'en': 'Steamed broccoli'},
    portion: {'vi': '1 bát lớn (~180g)', 'en': '180g bowl'},
    grams: 180,
    calories: 62,
    protein: 4.5,
    carbs: 12,
    fat: 0.7,
    micros: {
      'fiber': 5.4,
      'sugar': 2.5,
      'sodium': 55,
      'potassium': 530,
      'calcium': 75,
      'iron': 1.3,
      'magnesium': 38,
      'vitA': 140,
      'vitC': 115,
    },
    richIn: ['fiber', 'vitC', 'potassium'],
  ),
  SuggestedFood(
    name: {'vi': 'Khoai lang luộc', 'en': 'Boiled sweet potato'},
    portion: {'vi': '1 củ vừa (~150g)', 'en': '1 medium (~150g)'},
    grams: 150,
    calories: 130,
    protein: 2.5,
    carbs: 30,
    fat: 0.2,
    micros: {
      'fiber': 4.8,
      'sugar': 6.5,
      'sodium': 40,
      'potassium': 510,
      'calcium': 45,
      'magnesium': 38,
      'vitA': 1150,
      'vitC': 25,
    },
    richIn: ['vitA', 'fiber', 'potassium'],
  ),
  SuggestedFood(
    name: {'vi': 'Ổi tươi', 'en': 'Fresh guava'},
    portion: {'vi': '1 quả (~160g)', 'en': '1 fruit (~160g)'},
    grams: 160,
    calories: 108,
    protein: 4.1,
    carbs: 23,
    fat: 1.5,
    micros: {
      'fiber': 8.6,
      'sugar': 14,
      'sodium': 4,
      'potassium': 660,
      'magnesium': 35,
      'vitA': 50,
      'vitC': 360,
    },
    richIn: ['vitC', 'fiber', 'potassium'],
  ),
  SuggestedFood(
    name: {'vi': 'Cam / Bưởi tươi', 'en': 'Fresh orange / pomelo'},
    portion: {'vi': '200g múi bưởi/cam', 'en': '200g segments'},
    grams: 200,
    calories: 84,
    protein: 1.6,
    carbs: 20,
    fat: 0.2,
    micros: {
      'fiber': 3.6,
      'sugar': 14,
      'sodium': 2,
      'potassium': 410,
      'calcium': 60,
      'vitC': 112,
    },
    richIn: ['vitC', 'fiber'],
  ),
  SuggestedFood(
    name: {'vi': 'Chuối chín', 'en': 'Ripe banana'},
    portion: {'vi': '1 quả lớn (~120g)', 'en': '1 banana (~120g)'},
    grams: 120,
    calories: 106,
    protein: 1.3,
    carbs: 27,
    fat: 0.4,
    micros: {
      'fiber': 3.1,
      'sugar': 14.5,
      'sodium': 1,
      'potassium': 430,
      'magnesium': 33,
      'vitC': 10,
    },
    richIn: ['potassium', 'magnesium'],
  ),
  SuggestedFood(
    name: {'vi': 'Sữa tươi không đường', 'en': 'Unsweetened fresh milk'},
    portion: {'vi': '1 hộp 220ml', 'en': '1 carton (220ml)'},
    grams: 220,
    calories: 105,
    protein: 7.3,
    carbs: 10.3,
    fat: 3.8,
    micros: {
      'sugar': 10.3,
      'satFat': 2.3,
      'cholesterol': 18,
      'sodium': 95,
      'potassium': 330,
      'calcium': 275,
      'magnesium': 24,
      'zinc': 0.9,
      'vitA': 120,
      'vitD': 2.8,
      'vitB12': 1.2,
    },
    richIn: ['calcium', 'vitD', 'vitB12'],
  ),
  SuggestedFood(
    name: {'vi': 'Sữa chua Hy Lạp / không đường', 'en': 'Unsweetened yogurt'},
    portion: {'vi': '1 hộp 100g', 'en': '1 cup (100g)'},
    grams: 100,
    calories: 72,
    protein: 8.5,
    carbs: 4.5,
    fat: 2.0,
    micros: {
      'sugar': 4.0,
      'satFat': 1.2,
      'sodium': 45,
      'potassium': 160,
      'calcium': 140,
      'zinc': 0.7,
      'vitB12': 0.6,
    },
    richIn: ['calcium', 'protein'],
  ),
  SuggestedFood(
    name: {'vi': 'Nghêu / Hàu hấp sả', 'en': 'Steamed clams / oysters'},
    portion: {'vi': '120g thịt nghêu/hàu', 'en': '120g meat'},
    grams: 120,
    calories: 105,
    protein: 17,
    carbs: 4.5,
    fat: 1.8,
    micros: {
      'omega3': 0.6,
      'cholesterol': 55,
      'sodium': 160,
      'potassium': 320,
      'calcium': 95,
      'iron': 12.0,
      'magnesium': 38,
      'zinc': 14.0,
      'vitB12': 18.0,
    },
    richIn: ['zinc', 'iron', 'vitB12', 'protein'],
  ),
  SuggestedFood(
    name: {'vi': 'Hạt điều / Hạnh nhân / Hạt chia', 'en': 'Almonds, cashews & chia'},
    portion: {'vi': '1 nắm nhỏ (25g)', 'en': '1 handful (25g)'},
    grams: 25,
    calories: 142,
    protein: 5.0,
    carbs: 6.5,
    fat: 11.5,
    micros: {
      'fiber': 3.8,
      'satFat': 1.4,
      'omega3': 1.6,
      'sodium': 4,
      'potassium': 180,
      'calcium': 75,
      'iron': 1.4,
      'magnesium': 76,
      'zinc': 1.3,
    },
    richIn: ['magnesium', 'omega3', 'fiber', 'zinc'],
  ),
  SuggestedFood(
    name: {'vi': 'Yến mạch cán dẹt nấu cháo/sữa', 'en': 'Rolled oats'},
    portion: {'vi': '45g yến mạch khô', 'en': '45g dry oats'},
    grams: 45,
    calories: 170,
    protein: 6.0,
    carbs: 30,
    fat: 3.1,
    micros: {
      'fiber': 4.8,
      'sodium': 3,
      'potassium': 180,
      'iron': 2.0,
      'magnesium': 72,
      'zinc': 1.6,
    },
    richIn: ['fiber', 'magnesium'],
  ),
  SuggestedFood(
    name: {'vi': 'Cà rốt & Bí đỏ hấp', 'en': 'Steamed carrot & pumpkin'},
    portion: {'vi': '150g củ hấp', 'en': '150g steamed'},
    grams: 150,
    calories: 56,
    protein: 1.5,
    carbs: 13,
    fat: 0.3,
    micros: {
      'fiber': 4.0,
      'sugar': 5.2,
      'sodium': 45,
      'potassium': 450,
      'vitA': 1050,
      'vitC': 12,
    },
    richIn: ['vitA', 'fiber'],
  ),
];

class DietWarning {
  final String key;
  final String nutrientLabel;
  final double current;
  final double limit;
  final String unit;
  final String advice;
  final Color color;

  const DietWarning({
    required this.key,
    required this.nutrientLabel,
    required this.current,
    required this.limit,
    required this.unit,
    required this.advice,
    required this.color,
  });
}

class NutrientGap {
  final String key;
  final String label;
  final String unit;
  final double current;
  final double target;
  final Color color;
  final IconData icon;
  final List<SuggestedFood> foods;

  const NutrientGap({
    required this.key,
    required this.label,
    required this.unit,
    required this.current,
    required this.target,
    required this.color,
    required this.icon,
    required this.foods,
  });

  double get deficit => math.max(0, target - current);
  double get ratio => target <= 0 ? 1 : (current / target).clamp(0.0, 1.0);
}

class DietAdviceReport {
  final int score;
  final double remainingCalories;
  final List<DietWarning> warnings;
  final List<NutrientGap> gaps;

  const DietAdviceReport({
    required this.score,
    required this.remainingCalories,
    required this.warnings,
    required this.gaps,
  });
}

class DietAdvisor {
  static List<SuggestedFood> foodsForNutrient(
    String key, {
    double? maxCalories,
    int limit = 3,
  }) {
    final matching = kVietnameseSuggestedFoods
        .where((f) => f.richIn.contains(key) || f.amountOf(key) > 0)
        .toList();
    matching.sort((a, b) {
      final aRich = a.richIn.contains(key) ? 1 : 0;
      final bRich = b.richIn.contains(key) ? 1 : 0;
      if (aRich != bRich) return bRich.compareTo(aRich);
      // Prefer foods fitting calorie budget when tight (< 300 kcal left).
      if (maxCalories != null && maxCalories > 0 && maxCalories < 300) {
        final aFits = a.calories <= maxCalories + 40 ? 1 : 0;
        final bFits = b.calories <= maxCalories + 40 ? 1 : 0;
        if (aFits != bFits) return bFits.compareTo(aFits);
      }
      // Nutrient density per 100 kcal
      final aDensity = a.amountOf(key) / math.max(40, a.calories);
      final bDensity = b.amountOf(key) / math.max(40, b.calories);
      return bDensity.compareTo(aDensity);
    });
    return matching.take(limit).toList();
  }

  static DietAdviceReport analyze({
    required Totals totals,
    required UserProfile? profile,
    required int calorieGoal,
    required MacroGoals macroGoals,
    required String lang,
  }) {
    final evals = evaluateAllNutrients(totals, profile, calorieGoal);
    final score = computeNutritionScore(totals, macroGoals, evals);
    final remainingKcal = calorieGoal - totals.calories;

    // 1. Check upper-limit warnings
    final warnings = <DietWarning>[];
    for (final e in evals) {
      if (e.spec.goalType == NutrientGoalType.maximum && e.ratio >= 0.85) {
        warnings.add(
          DietWarning(
            key: e.spec.key,
            nutrientLabel: e.spec.label(lang),
            current: e.value,
            limit: e.target,
            unit: e.spec.unit,
            color: e.status == NutrientStatus.excess
                ? const Color(0xFFE11D48)
                : const Color(0xFFF59E0B),
            advice: _warningAdvice(e.spec.key, lang, e.status == NutrientStatus.excess),
          ),
        );
      }
    }

    // 2. Identify lacking nutrients (Protein + beneficial micros < 75% target)
    final gaps = <NutrientGap>[];
    if (macroGoals.protein > 0 && totals.protein < macroGoals.protein * 0.80) {
      gaps.add(
        NutrientGap(
          key: 'protein',
          label: lang == 'vi' ? 'Đạm (Protein)' : 'Protein',
          unit: 'g',
          current: totals.protein,
          target: macroGoals.protein,
          color: const Color(0xFFF43F5E),
          icon: Icons.fitness_center_rounded,
          foods: foodsForNutrient('protein', maxCalories: remainingKcal),
        ),
      );
    }

    // Priority weights so high-impact everyday nutrients surface first
    const priorityWeight = <String, double>{
      'fiber': 1.25,
      'iron': 1.20,
      'calcium': 1.18,
      'vitC': 1.12,
      'potassium': 1.12,
      'vitD': 1.08,
      'omega3': 1.05,
      'magnesium': 1.05,
      'zinc': 1.0,
      'vitA': 1.0,
      'vitB12': 1.0,
    };

    final microCandidates = evals
        .where(
          (e) =>
              e.spec.goalType == NutrientGoalType.minimum && e.ratio < 0.75,
        )
        .toList()
      ..sort((a, b) {
        final scoreA = (1 - a.ratio) * (priorityWeight[a.spec.key] ?? 1.0);
        final scoreB = (1 - b.ratio) * (priorityWeight[b.spec.key] ?? 1.0);
        return scoreB.compareTo(scoreA);
      });

    for (final e in microCandidates) {
      gaps.add(
        NutrientGap(
          key: e.spec.key,
          label: e.spec.label(lang),
          unit: e.spec.unit,
          current: e.value,
          target: e.target,
          color: e.spec.color,
          icon: e.spec.icon,
          foods: foodsForNutrient(e.spec.key, maxCalories: remainingKcal),
        ),
      );
    }

    return DietAdviceReport(
      score: score,
      remainingCalories: remainingKcal,
      warnings: warnings,
      gaps: gaps,
    );
  }

  static String _warningAdvice(String key, String lang, bool exceeded) {
    final vi = lang == 'vi';
    switch (key) {
      case 'sodium':
        return vi
            ? (exceeded
                ? 'Đã vượt ngưỡng muối khuyến nghị: hạn chế húp hết nước lèo phở/bún, giảm chấm nước mắm/tương, uống đủ nước và bổ sung trái cây giàu Kali (chuối, ổi, rau xanh).'
                : 'Lượng Natri sắp chạm ngưỡng: bữa tiếp theo nên ưu tiên món luộc/hấp nhạt, hạn chế đồ kho mặn hoặc thực phẩm chế biến sẵn.')
            : (exceeded
                ? 'Sodium limit exceeded: skip broth & dipping sauces for remaining meals, hydrate well, and add potassium-rich produce (banana, leafy greens).'
                : 'Approaching sodium limit: choose lightly seasoned steamed/boiled foods next.');
      case 'sugar':
        return vi
            ? 'Hạn chế trà sữa, nước ngọt, bánh kẹo ở bữa còn lại; ưu tiên trái cây nguyên quả giàu chất xơ (ổi, bưởi) và đồ uống không đường.'
            : 'Avoid sugary drinks and sweets for remaining meals; opt for whole high-fiber fruit and unsweetened beverages.';
      case 'satFat':
        return vi
            ? 'Giảm thịt mỡ, da gà, đồ chiên rán; chuyển sang cá, ức gà, đậu phụ hoặc các loại hạt giàu chất béo tốt.'
            : 'Cut back on fatty cuts, skin, and fried items; switch to fish, tofu, lean poultry, or nuts.';
      case 'cholesterol':
        return vi
            ? 'Hạn chế thêm nội tạng, lòng đỏ trứng hoặc mỡ động vật hôm nay; tăng cường rau xanh và yến mạch giàu chất xơ hòa tan.'
            : 'Limit organ meats, extra egg yolks, and animal fats today; add soluble fiber from oats and vegetables.';
      default:
        return '';
    }
  }
}
