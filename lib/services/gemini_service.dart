import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../utils/micronutrients.dart';

double _parseNumJson(dynamic v) {
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v) ?? 0;
  return 0;
}

Map<String, double> _extractMicrosJson(Map<String, dynamic> m) {
  final out = <String, double>{};
  final nested = m['micros'];
  final src = nested is Map ? nested : m;
  for (final k in kMicroKeys) {
    final val = _parseNumJson(src[k] ?? m[k]);
    if (val > 0) out[k] = val;
  }
  return out;
}

/// One food item estimated by the AI.
class DetectedFood {
  String name;
  double grams;
  double calories;
  double protein;
  double carbs;
  double fat;
  Map<String, double> micros;
  double confidence;

  DetectedFood({
    required this.name,
    this.grams = 0,
    this.calories = 0,
    this.protein = 0,
    this.carbs = 0,
    this.fat = 0,
    Map<String, double>? micros,
    this.confidence = 0,
  }) : micros = micros != null ? Map<String, double>.from(micros) : {};

  factory DetectedFood.fromJson(Map<String, dynamic> m) {
    return DetectedFood(
      name: (m['name'] ?? '').toString(),
      grams: _parseNumJson(m['grams']),
      calories: _parseNumJson(m['calories']),
      protein: _parseNumJson(m['protein']),
      carbs: _parseNumJson(m['carbs']),
      fat: _parseNumJson(m['fat']),
      micros: _extractMicrosJson(m),
      confidence: _parseNumJson(m['confidence']),
    );
  }
}

/// One dish suggested by AI to fill today's nutrient gaps.
class AiMealSuggestion {
  final String name;
  final String why;
  final double grams;
  final double calories;
  final double protein;
  final double carbs;
  final double fat;
  final Map<String, double> micros;
  final List<String> highlights;

  const AiMealSuggestion({
    required this.name,
    required this.why,
    required this.grams,
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fat,
    required this.micros,
    required this.highlights,
  });

  factory AiMealSuggestion.fromJson(Map<String, dynamic> m) =>
      AiMealSuggestion(
        name: (m['name'] ?? m['mealName'] ?? '').toString(),
        why: (m['why'] ?? '').toString(),
        grams: _parseNumJson(m['grams']),
        calories: _parseNumJson(m['calories']),
        protein: _parseNumJson(m['protein']),
        carbs: _parseNumJson(m['carbs']),
        fat: _parseNumJson(m['fat']),
        micros: _extractMicrosJson(m),
        highlights: (m['highlights'] as List? ?? const [])
            .map((e) => e.toString())
            .where((s) => s.isNotEmpty)
            .toList(),
      );
}

class AiDietPlan {
  final String summary;
  final List<AiMealSuggestion> meals;
  final List<String> tips;

  const AiDietPlan({
    required this.summary,
    required this.meals,
    required this.tips,
  });
}

class GeminiException implements Exception {
  final String message;
  GeminiException(this.message);
  @override
  String toString() => message;
}

const String _kMicroSchemaNote = '''
"micros":{"fiber":number,"omega3":number,"sugar":number,"satFat":number,"cholesterol":number,"sodium":number,"potassium":number,"calcium":number,"iron":number,"magnesium":number,"zinc":number,"vitA":number,"vitC":number,"vitD":number,"vitB12":number}
Units for the TOTAL portion (not per 100g):
- grams (g): protein, carbs, fat, fiber, omega3, sugar, satFat
- milligrams (mg): cholesterol, sodium, potassium, calcium, iron, magnesium, zinc, vitC
- micrograms (mcg): vitA (RAE), vitD, vitB12
Provide realistic non-zero estimates for micronutrients naturally present in each dish (e.g. pho broth has high sodium ~1200-1800mg; beef has iron, zinc & B12; vegetables/fruits have fiber, potassium, vitA, vitC; milk/tofu/seafood have calcium).''';

/// Calls the Gemini API (generateContent) with an image or a natural-language
/// meal description and asks for a structured JSON nutrition estimate.
class GeminiService {
  final String apiKey;
  final String model;

  GeminiService({required this.apiKey, required this.model});

  static const _base = 'https://generativelanguage.googleapis.com/v1beta';

  Uri get _url => Uri.parse('$_base/models/$model:generateContent');

  String _imagePrompt(String lang, String? hint) {
    final language = lang == 'vi' ? 'Vietnamese' : 'English';
    return '''
You are a professional nutritionist. Identify every distinct food and drink item visible in the photo and estimate its portion size, macronutrients, and micronutrients.
Be especially knowledgeable about Vietnamese and Asian dishes (e.g. phở, bún bò, cơm tấm, bánh mì, gỏi cuốn, xôi, chè, cà phê sữa đá, trà sữa).
Estimate the portion weight in grams from visual cues (plate/bowl size, utensils, hands). For a single composite bowl like phở, return it as ONE item including broth, noodles and toppings.
${hint != null && hint.trim().isNotEmpty ? 'User hint about the meal (trust it): "${hint.trim()}".' : ''}
Return ONLY a JSON object, no markdown, with this exact shape:
{"items":[{"name":string,"grams":number,"calories":number,"protein":number,"carbs":number,"fat":number,"confidence":number,$_kMicroSchemaNote
- "name": concise dish name in $language.
- calories in kcal for the estimated portion.
- "confidence": 0..1.
- If there is no food in the image return {"items":[]}.
''';
  }

  String _textPrompt(String lang, String description) {
    final language = lang == 'vi' ? 'Vietnamese' : 'English';
    return '''
You are a professional nutritionist specialized in Vietnamese and international cuisine.
The user described what they ate or drank:
"""
${description.trim()}
"""

Break the description down into each distinct food or drink item and calculate realistic macro and micronutrient values:
- Respect exact quantities, sizes, or modifiers mentioned by the user (e.g. "2 quả", "150g", "1 hộp 180ml", "tô lớn", "tô nhỏ", "ít cơm", "không đường", "ít đường", "thêm quẩy").
- When no weight is stated, use standard Vietnamese/Asian serving weights in grams (or ml≈g for drinks).
- Multiply grams, calories, macros, and all micros by the quantity eaten (e.g. "2 quả trứng luộc" -> ~100g total, ~155 kcal total).
Return ONLY a JSON object, no markdown, with this exact shape:
{"items":[{"name":string,"grams":number,"calories":number,"protein":number,"carbs":number,"fat":number,"confidence":number,$_kMicroSchemaNote
- "name": concise dish name (include quantity if >1, e.g. "Trứng gà luộc (2 quả)") in $language.
- "confidence": 0..1 based on how specific the description is.
- If the input does not mention any food or drink, return {"items":[]}.
''';
  }

  Future<List<DetectedFood>> analyzeImage(
    Uint8List imageBytes, {
    String mimeType = 'image/jpeg',
    String lang = 'vi',
    String? hint,
  }) async {
    final body = {
      'contents': [
        {
          'role': 'user',
          'parts': [
            {'text': _imagePrompt(lang, hint)},
            {
              'inline_data': {
                'mime_type': mimeType,
                'data': base64Encode(imageBytes),
              }
            },
          ],
        }
      ],
      'generationConfig': {
        'responseMimeType': 'application/json',
      },
    };
    final text = await _call(body);
    return _parse(text);
  }

  /// Estimate nutrition from a natural-language meal description.
  Future<List<DetectedFood>> analyzeText(
    String description, {
    String lang = 'vi',
  }) async {
    final body = {
      'contents': [
        {
          'role': 'user',
          'parts': [
            {'text': _textPrompt(lang, description)},
          ],
        }
      ],
      'generationConfig': {'responseMimeType': 'application/json'},
    };
    return _parse(await _call(body));
  }

  /// Generate personalized Vietnamese-friendly dish recommendations to fill
  /// current macro & micronutrient gaps while respecting upper limits.
  Future<AiDietPlan> suggestDiet({
    required String lang,
    required String goalName,
    required int calorieGoal,
    required double eatenCalories,
    required String intakeSummary,
    required String gapsSummary,
    required String warningsSummary,
  }) async {
    final language = lang == 'vi' ? 'Vietnamese' : 'English';
    final remaining = (calorieGoal - eatenCalories).round();
    final prompt = '''
You are an expert clinical nutritionist specializing in practical, delicious everyday Vietnamese meals.
User goal: $goalName | Daily target: $calorieGoal kcal | Eaten: ${eatenCalories.round()} kcal | Remaining budget: $remaining kcal.
Current macro & micro intake: $intakeSummary
Nutrients currently lacking: ${gapsSummary.isEmpty ? 'None major' : gapsSummary}
Nutrients near/over upper limit (avoid adding more!): ${warningsSummary.isEmpty ? 'None' : warningsSummary}

Suggest 3 practical, easy-to-find dishes or meal combos in $language that specifically replenish the lacking nutrients while staying appropriate for the remaining calorie budget and avoiding any excess nutrients (e.g. low sodium/low sugar if warned).
Return ONLY a JSON object with this exact shape:
{
  "summary": "1-2 concise encouraging sentences summarizing their current nutrition balance and priority focus in $language",
  "meals": [
    {
      "name": "Dish name with portion in $language",
      "why": "Short explanation of which missing nutrients it boosts in $language",
      "grams": number,
      "calories": number,
      "protein": number,
      "carbs": number,
      "fat": number,
      "highlights": ["e.g. +5.4mg Sắt", "+280mg Canxi"],
      $_kMicroSchemaNote
    }
  ],
  "tips": ["2-3 short actionable habit tips in $language (e.g. pairing Vit C with Iron, hydration, meal timing)"]
}
''';
    final body = {
      'contents': [
        {
          'role': 'user',
          'parts': [
            {'text': prompt},
          ],
        }
      ],
      'generationConfig': {'responseMimeType': 'application/json'},
    };
    final raw = await _call(body);
    return _parseDietPlan(raw);
  }

  /// Lightweight connectivity / key check.
  Future<void> test() async {
    await _call({
      'contents': [
        {
          'role': 'user',
          'parts': [
            {'text': 'Reply with the single word OK.'}
          ]
        }
      ],
    });
  }

  Future<String> _call(Map<String, dynamic> body) async {
    if (apiKey.isEmpty) throw GeminiException('Missing API key');
    final http.Response res;
    try {
      res = await http
          .post(
            _url,
            headers: {
              'Content-Type': 'application/json',
              'x-goog-api-key': apiKey,
            },
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 90));
    } catch (e) {
      throw GeminiException('Network error: $e');
    }
    final Map<String, dynamic> data;
    try {
      data = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    } catch (_) {
      throw GeminiException('HTTP ${res.statusCode}');
    }
    if (res.statusCode != 200) {
      final msg =
          (data['error'] as Map?)?['message'] ?? 'HTTP ${res.statusCode}';
      throw GeminiException('$msg');
    }
    final candidates = data['candidates'] as List?;
    if (candidates == null || candidates.isEmpty) {
      final reason = (data['promptFeedback'] as Map?)?['blockReason'];
      throw GeminiException(
          'Empty response${reason != null ? ' ($reason)' : ''}');
    }
    final parts =
        ((candidates.first as Map)['content'] as Map?)?['parts'] as List?;
    final text = parts
            ?.where((p) => (p as Map)['thought'] != true)
            .map((p) => (p as Map)['text'] ?? '')
            .join() ??
        '';
    return text;
  }

  dynamic _decodeCleanedJson(String text) {
    var t = text.trim();
    final fence = RegExp(r'```(?:json)?\s*([\s\S]*?)```');
    final m = fence.firstMatch(t);
    if (m != null) t = m.group(1)!.trim();
    final start = t.indexOf(RegExp(r'[\[{]'));
    if (start > 0) t = t.substring(start);
    try {
      return jsonDecode(t);
    } catch (_) {
      throw GeminiException('Could not parse AI response');
    }
  }

  List<DetectedFood> _parse(String text) {
    final decoded = _decodeCleanedJson(text);
    final List items = decoded is List
        ? decoded
        : (decoded is Map ? (decoded['items'] as List? ?? []) : []);
    return items
        .whereType<Map>()
        .map((e) => DetectedFood.fromJson(e.cast<String, dynamic>()))
        .where((e) => e.name.isNotEmpty)
        .toList();
  }

  AiDietPlan _parseDietPlan(String text) {
    final decoded = _decodeCleanedJson(text);
    if (decoded is! Map) {
      throw GeminiException('Could not parse AI diet plan');
    }
    final meals = (decoded['meals'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => AiMealSuggestion.fromJson(e.cast<String, dynamic>()))
        .where((m) => m.name.isNotEmpty)
        .toList();
    final tips = (decoded['tips'] as List? ?? const [])
        .map((e) => e.toString())
        .where((s) => s.isNotEmpty)
        .toList();
    return AiDietPlan(
      summary: (decoded['summary'] ?? '').toString(),
      meals: meals,
      tips: tips,
    );
  }
}
