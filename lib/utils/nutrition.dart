import '../models.dart';

/// Activity multipliers for TDEE.
const Map<ActivityLevel, double> activityFactor = {
  ActivityLevel.sedentary: 1.2,
  ActivityLevel.light: 1.375,
  ActivityLevel.moderate: 1.55,
  ActivityLevel.active: 1.725,
  ActivityLevel.veryActive: 1.9,
};

int ageOf(UserProfile p) => DateTime.now().year - p.birthYear;

/// Basal Metabolic Rate – Mifflin-St Jeor equation.
double bmr(UserProfile p, double weightKg) {
  final base = 10 * weightKg + 6.25 * p.heightCm - 5 * ageOf(p);
  return p.gender == Gender.male ? base + 5 : base - 161;
}

/// Total Daily Energy Expenditure.
double tdee(UserProfile p, double weightKg) =>
    bmr(p, weightKg) * activityFactor[p.activity]!;

/// ~7700 kcal per kg of body fat.
double dailyAdjustment(UserProfile p) {
  final delta = p.weeklyRate * 7700 / 7;
  switch (p.goal) {
    case Goal.lose:
      return -delta;
    case Goal.gain:
      return delta;
    case Goal.maintain:
      return 0;
  }
}

/// Daily calorie goal. Never below a safe floor.
int calorieGoal(UserProfile p, double currentWeightKg) {
  if (p.customCalories != null && p.customCalories! > 0) {
    return p.customCalories!;
  }
  final floor = p.gender == Gender.male ? 1500.0 : 1200.0;
  final v = tdee(p, currentWeightKg) + dailyAdjustment(p);
  return (v < floor ? floor : v).round();
}

class MacroGoals {
  final double protein, carbs, fat;
  const MacroGoals(this.protein, this.carbs, this.fat);
}

MacroGoals macroGoals(UserProfile p, int calories) => MacroGoals(
      calories * p.proteinPct / 100 / 4,
      calories * p.carbsPct / 100 / 4,
      calories * p.fatPct / 100 / 9,
    );

double bmi(double weightKg, double heightCm) {
  final h = heightCm / 100;
  return h <= 0 ? 0 : weightKg / (h * h);
}

/// Returns an l10n key describing the BMI category (Asian cut-offs, WHO).
String bmiCategoryKey(double v) {
  if (v < 18.5) return 'bmiUnder';
  if (v < 23) return 'bmiNormal';
  if (v < 25) return 'bmiOver';
  return 'bmiObese';
}
