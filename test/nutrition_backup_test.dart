import 'dart:convert';

import 'package:calo_snap/models.dart';
import 'package:calo_snap/services/backup_service.dart';
import 'package:calo_snap/services/gemini_service.dart';
import 'package:calo_snap/utils/nutrition.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('BMR, TDEE, calorieGoal and macroGoals calculate accurately', () {
    final nowYear = DateTime.now().year;
    final profile = UserProfile(
      name: 'Test',
      gender: Gender.male,
      birthYear: nowYear - 30,
      heightCm: 170,
      startWeightKg: 70,
      targetWeightKg: 65,
      activity: ActivityLevel.light,
      goal: Goal.lose,
      weeklyRate: 0.5,
      proteinPct: 30,
      carbsPct: 40,
      fatPct: 30,
    );

    // Mifflin-St Jeor male: 10*70 + 6.25*170 - 5*30 + 5 = 700 + 1062.5 - 150 + 5 = 1617.5
    expect(bmr(profile, 70), closeTo(1617.5, 0.01));
    // TDEE light (1.375): 1617.5 * 1.375 = 2224.0625
    expect(tdee(profile, 70), closeTo(2224.0625, 0.01));
    // Lose 0.5 kg/week -> -550 kcal/day -> ~1674 kcal
    expect(calorieGoal(profile, 70), 1674);

    final macros = macroGoals(profile, 2000);
    expect(macros.protein, closeTo(150, 0.01));
    expect(macros.carbs, closeTo(200, 0.01));
    expect(macros.fat, closeTo(66.67, 0.05));

    expect(bmi(70, 170), closeTo(24.22, 0.05));
    expect(bmiCategoryKey(24.22), 'bmiOver');
  });

  test('FoodEntry, WeightLog, DetectedFood and BackupService decode roundtrip', () {
    final food = FoodEntry(
      id: 'f1',
      date: '2026-12-22',
      time: 1000,
      meal: MealType.breakfast,
      name: 'Phở bò tái',
      grams: 450,
      calories: 480,
      protein: 28,
      carbs: 58,
      fat: 14,
      imagePath: '/tmp/local.jpg',
      updatedAt: 2000,
    );
    final exported = food.toJson();
    expect(exported.containsKey('imagePath'), isFalse);
    final restored = FoodEntry.fromMap(exported);
    expect(restored.name, 'Phở bò tái');
    expect(restored.calories, 480);
    expect(restored.meal, MealType.breakfast);

    final detected = DetectedFood.fromJson({
      'name': 'Cơm tấm sườn',
      'grams': '380',
      'calories': 620,
      'protein': 32,
      'carbs': 75,
      'fat': 21,
      'confidence': 0.9,
    });
    expect(detected.grams, 380);
    expect(detected.confidence, 0.9);

    final rawBackup = jsonEncode({
      'app': 'CaloSnap',
      'version': 1,
      'foods': [exported],
      'weights': [
        WeightLog(id: 'w1', date: '2026-12-22', weightKg: 69.5, updatedAt: 2000)
            .toMap()
      ],
    });
    final decoded = BackupService.decode(rawBackup);
    expect((decoded['foods'] as List).length, 1);
    expect(() => BackupService.decode('{"app":"Other"}'), throwsFormatException);
  });
}
