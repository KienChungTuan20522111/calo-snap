import 'dart:convert';

import 'package:intl/intl.dart';

enum MealType { breakfast, lunch, dinner, snack }

enum Gender { male, female }

enum Goal { lose, maintain, gain }

enum ActivityLevel { sedentary, light, moderate, active, veryActive }

final DateFormat dayFormat = DateFormat('yyyy-MM-dd');

String dayKey(DateTime d) => dayFormat.format(d);

DateTime parseDay(String s) => dayFormat.parse(s);

double _d(dynamic v) => v == null ? 0 : (v as num).toDouble();

Map<String, double> _decodeMicros(dynamic raw) {
  if (raw == null) return {};
  Map? m;
  if (raw is Map) {
    m = raw;
  } else if (raw is String && raw.isNotEmpty) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) m = decoded;
    } catch (_) {}
  }
  if (m == null) return {};
  final out = <String, double>{};
  m.forEach((k, v) {
    final val = v is num
        ? v.toDouble()
        : (v is String ? double.tryParse(v) ?? 0 : 0.0);
    if (val > 0) out[k.toString()] = val;
  });
  return out;
}

/// A single food item eaten (one row in the diary).
class FoodEntry {
  final String id;
  String date; // yyyy-MM-dd
  int time; // epoch ms
  MealType meal;
  String name;
  double grams;
  double calories;
  double protein;
  double carbs;
  double fat;

  /// Extended macro & micronutrient amounts for this portion (fiber, sugar,
  /// satFat, cholesterol, omega3, sodium, potassium, calcium, iron, magnesium,
  /// zinc, vitA, vitC, vitD, vitB12).
  Map<String, double> micros;
  String? imagePath;
  String? note;
  int updatedAt;
  bool deleted;

  FoodEntry({
    required this.id,
    required this.date,
    required this.time,
    required this.meal,
    required this.name,
    this.grams = 0,
    this.calories = 0,
    this.protein = 0,
    this.carbs = 0,
    this.fat = 0,
    Map<String, double>? micros,
    this.imagePath,
    this.note,
    required this.updatedAt,
    this.deleted = false,
  }) : micros = micros != null ? Map<String, double>.from(micros) : {};

  double micro(String key) => micros[key] ?? 0;

  Map<String, dynamic> toMap() => {
        'id': id,
        'date': date,
        'time': time,
        'meal': meal.name,
        'name': name,
        'grams': grams,
        'calories': calories,
        'protein': protein,
        'carbs': carbs,
        'fat': fat,
        'micros': micros.isEmpty ? null : jsonEncode(micros),
        'imagePath': imagePath,
        'note': note,
        'updatedAt': updatedAt,
        'deleted': deleted ? 1 : 0,
      };

  /// Export map (no local image path; micros exported as structured map).
  Map<String, dynamic> toJson() => {
        ...(toMap()..remove('imagePath')),
        'micros': micros,
      };

  factory FoodEntry.fromMap(Map<String, dynamic> m) => FoodEntry(
        id: m['id'] as String,
        date: m['date'] as String,
        time: (m['time'] as num).toInt(),
        meal: MealType.values.firstWhere((e) => e.name == m['meal'],
            orElse: () => MealType.snack),
        name: (m['name'] ?? '') as String,
        grams: _d(m['grams']),
        calories: _d(m['calories']),
        protein: _d(m['protein']),
        carbs: _d(m['carbs']),
        fat: _d(m['fat']),
        micros: _decodeMicros(m['micros']),
        imagePath: m['imagePath'] as String?,
        note: m['note'] as String?,
        updatedAt: (m['updatedAt'] as num?)?.toInt() ?? 0,
        deleted: (m['deleted'] == 1 || m['deleted'] == true),
      );
}

/// One weight measurement per day.
class WeightLog {
  final String id;
  String date;
  double weightKg;
  int updatedAt;
  bool deleted;

  WeightLog({
    required this.id,
    required this.date,
    required this.weightKg,
    required this.updatedAt,
    this.deleted = false,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'date': date,
        'weightKg': weightKg,
        'updatedAt': updatedAt,
        'deleted': deleted ? 1 : 0,
      };

  factory WeightLog.fromMap(Map<String, dynamic> m) => WeightLog(
        id: m['id'] as String,
        date: m['date'] as String,
        weightKg: _d(m['weightKg']),
        updatedAt: (m['updatedAt'] as num?)?.toInt() ?? 0,
        deleted: (m['deleted'] == 1 || m['deleted'] == true),
      );
}

class UserProfile {
  String name;
  Gender gender;
  int birthYear;
  double heightCm;
  double startWeightKg;
  double targetWeightKg;
  ActivityLevel activity;
  Goal goal;

  /// kg per week (0.25 / 0.5 / 0.75 / 1.0)
  double weeklyRate;

  /// Manual override of the daily calorie goal. null = auto.
  int? customCalories;

  /// Macro split in percent of calories.
  int proteinPct;
  int carbsPct;
  int fatPct;
  int updatedAt;

  UserProfile({
    this.name = '',
    this.gender = Gender.male,
    this.birthYear = 1995,
    this.heightCm = 170,
    this.startWeightKg = 70,
    this.targetWeightKg = 65,
    this.activity = ActivityLevel.light,
    this.goal = Goal.lose,
    this.weeklyRate = 0.5,
    this.customCalories,
    this.proteinPct = 30,
    this.carbsPct = 40,
    this.fatPct = 30,
    this.updatedAt = 0,
  });

  Map<String, dynamic> toJson() => {
        'name': name,
        'gender': gender.name,
        'birthYear': birthYear,
        'heightCm': heightCm,
        'startWeightKg': startWeightKg,
        'targetWeightKg': targetWeightKg,
        'activity': activity.name,
        'goal': goal.name,
        'weeklyRate': weeklyRate,
        'customCalories': customCalories,
        'proteinPct': proteinPct,
        'carbsPct': carbsPct,
        'fatPct': fatPct,
        'updatedAt': updatedAt,
      };

  factory UserProfile.fromJson(Map<String, dynamic> m) => UserProfile(
        name: (m['name'] ?? '') as String,
        gender: Gender.values.firstWhere((e) => e.name == m['gender'],
            orElse: () => Gender.male),
        birthYear: (m['birthYear'] as num?)?.toInt() ?? 1995,
        heightCm: _d(m['heightCm'] ?? 170),
        startWeightKg: _d(m['startWeightKg'] ?? 70),
        targetWeightKg: _d(m['targetWeightKg'] ?? 65),
        activity: ActivityLevel.values.firstWhere(
            (e) => e.name == m['activity'],
            orElse: () => ActivityLevel.light),
        goal: Goal.values
            .firstWhere((e) => e.name == m['goal'], orElse: () => Goal.lose),
        weeklyRate: _d(m['weeklyRate'] ?? 0.5),
        customCalories: (m['customCalories'] as num?)?.toInt(),
        proteinPct: (m['proteinPct'] as num?)?.toInt() ?? 30,
        carbsPct: (m['carbsPct'] as num?)?.toInt() ?? 40,
        fatPct: (m['fatPct'] as num?)?.toInt() ?? 30,
        updatedAt: (m['updatedAt'] as num?)?.toInt() ?? 0,
      );

  UserProfile copy() => UserProfile.fromJson(toJson());
}

/// Daily totals helper (macros + micronutrients).
class Totals {
  double calories = 0, protein = 0, carbs = 0, fat = 0;
  final Map<String, double> micros = {};

  double micro(String key) => micros[key] ?? 0;

  void add(FoodEntry e) {
    calories += e.calories;
    protein += e.protein;
    carbs += e.carbs;
    fat += e.fat;
    e.micros.forEach((k, v) {
      micros[k] = (micros[k] ?? 0) + v;
    });
  }

  void addTotals(Totals other) {
    calories += other.calories;
    protein += other.protein;
    carbs += other.carbs;
    fat += other.fat;
    other.micros.forEach((k, v) {
      micros[k] = (micros[k] ?? 0) + v;
    });
  }

  Totals dividedBy(num n) {
    if (n <= 0) return Totals();
    final out = Totals()
      ..calories = calories / n
      ..protein = protein / n
      ..carbs = carbs / n
      ..fat = fat / n;
    micros.forEach((k, v) => out.micros[k] = v / n);
    return out;
  }
}
