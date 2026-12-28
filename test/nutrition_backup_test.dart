import 'dart:convert';

import 'package:calo_snap/models.dart';
import 'package:calo_snap/services/backup_service.dart';
import 'package:calo_snap/services/gemini_service.dart';
import 'package:calo_snap/utils/micronutrients.dart';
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

  test('FoodEntry, WeightLog, DetectedFood and BackupService decode roundtrip with micros', () {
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
      micros: {
        'fiber': 2.5,
        'sodium': 1450,
        'iron': 3.2,
        'vitB12': 2.1,
      },
      imagePath: '/tmp/local.jpg',
      updatedAt: 2000,
    );

    // SQLite map roundtrip (micros stored as JSON string)
    final dbRow = food.toMap();
    expect(dbRow['micros'], isA<String>());
    final fromDb = FoodEntry.fromMap(dbRow);
    expect(fromDb.micro('sodium'), 1450);
    expect(fromDb.micro('iron'), closeTo(3.2, 0.01));

    // Export JSON roundtrip (micros stored as Map, backward-compatible)
    final exported = food.toJson();
    expect(exported.containsKey('imagePath'), isFalse);
    expect(exported['micros'], isA<Map>());
    final restored = FoodEntry.fromMap(exported);
    expect(restored.name, 'Phở bò tái');
    expect(restored.calories, 480);
    expect(restored.meal, MealType.breakfast);
    expect(restored.micro('fiber'), 2.5);

    // Legacy v1.2 entry without micros field decodes cleanly
    final legacy = FoodEntry.fromMap({
      'id': 'legacy1',
      'date': '2026-12-20',
      'time': 500,
      'meal': 'lunch',
      'name': 'Cơm gà',
      'grams': 300,
      'calories': 520,
      'protein': 30,
      'carbs': 60,
      'fat': 16,
      'updatedAt': 1000,
    });
    expect(legacy.micros, isEmpty);

    final detected = DetectedFood.fromJson({
      'name': 'Cơm tấm sườn',
      'grams': '380',
      'calories': 620,
      'protein': 32,
      'carbs': 75,
      'fat': 21,
      'confidence': 0.9,
      'micros': {'fiber': 3.4, 'sodium': 980, 'iron': '2.8'},
    });
    expect(detected.grams, 380);
    expect(detected.confidence, 0.9);
    expect(detected.micros['sodium'], 980);
    expect(detected.micros['iron'], closeTo(2.8, 0.01));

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

  test('Micronutrient RDA targets, limits and DietAdvisor suggestions work', () {
    final nowYear = DateTime.now().year;
    final femaleProfile = UserProfile(
      gender: Gender.female,
      birthYear: nowYear - 28,
      heightCm: 160,
      startWeightKg: 55,
      targetWeightKg: 52,
    );
    final totals = Totals();
    totals.add(
      FoodEntry(
        id: 'e1',
        date: '2026-12-27',
        time: 1000,
        meal: MealType.lunch,
        name: 'Mì gói + xúc xích',
        grams: 350,
        calories: 520,
        protein: 14,
        carbs: 68,
        fat: 21,
        micros: {
          'fiber': 2.0,
          'sodium': 2250, // exceeds 2000mg WHO limit
          'sugar': 8,
          'satFat': 9,
          'iron': 1.5, // female <=50 needs 18mg
          'calcium': 60, // needs 1000mg
        },
        updatedAt: 1000,
      ),
    );

    final goal = 1600;
    final macros = macroGoals(femaleProfile, goal);
    final report = DietAdvisor.analyze(
      totals: totals,
      profile: femaleProfile,
      calorieGoal: goal,
      macroGoals: macros,
      lang: 'vi',
    );

    // Sodium exceeded -> warning triggered
    expect(report.warnings.any((w) => w.key == 'sodium'), isTrue);
    // Iron, Calcium, Fiber, Protein should appear in gaps with Vietnamese food recommendations
    expect(report.gaps.any((g) => g.key == 'iron' && g.foods.isNotEmpty), isTrue);
    expect(report.gaps.any((g) => g.key == 'calcium' && g.foods.isNotEmpty), isTrue);
    expect(report.gaps.any((g) => g.key == 'fiber' && g.foods.isNotEmpty), isTrue);
    expect(report.score, inInclusiveRange(1, 95));
  });
}
