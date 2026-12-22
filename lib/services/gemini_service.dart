import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

/// One food item estimated by the AI.
class DetectedFood {
  String name;
  double grams;
  double calories;
  double protein;
  double carbs;
  double fat;
  double confidence;

  DetectedFood({
    required this.name,
    this.grams = 0,
    this.calories = 0,
    this.protein = 0,
    this.carbs = 0,
    this.fat = 0,
    this.confidence = 0,
  });

  factory DetectedFood.fromJson(Map<String, dynamic> m) {
    double n(String k) {
      final v = m[k];
      if (v is num) return v.toDouble();
      if (v is String) return double.tryParse(v) ?? 0;
      return 0;
    }

    return DetectedFood(
      name: (m['name'] ?? '').toString(),
      grams: n('grams'),
      calories: n('calories'),
      protein: n('protein'),
      carbs: n('carbs'),
      fat: n('fat'),
      confidence: n('confidence'),
    );
  }
}

class GeminiException implements Exception {
  final String message;
  GeminiException(this.message);
  @override
  String toString() => message;
}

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
You are a professional nutritionist. Identify every distinct food and drink item visible in the photo and estimate its portion size and nutrition.
Be especially knowledgeable about Vietnamese and Asian dishes (e.g. phở, bún bò, cơm tấm, bánh mì, gỏi cuốn, xôi, chè, cà phê sữa đá, trà sữa).
Estimate the portion weight in grams from visual cues (plate/bowl size, utensils, hands). For a single composite bowl like phở, return it as ONE item including broth, noodles and toppings.
${hint != null && hint.trim().isNotEmpty ? 'User hint about the meal (trust it): "${hint.trim()}".' : ''}
Return ONLY a JSON object, no markdown, with this exact shape:
{"items":[{"name":string,"grams":number,"calories":number,"protein":number,"carbs":number,"fat":number,"confidence":number}]}
- "name": concise dish name in $language.
- calories in kcal, protein/carbs/fat in grams, for the estimated portion (not per 100g).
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

Break the description down into each distinct food or drink item and calculate realistic nutrition values:
- Respect exact quantities, sizes, or modifiers mentioned by the user (e.g. "2 quả", "150g", "1 hộp 180ml", "tô lớn", "tô nhỏ", "ít cơm", "không đường", "ít đường", "thêm quẩy").
- When no weight is stated, use standard Vietnamese/Asian serving weights in grams (or ml≈g for drinks).
- Multiply grams, calories, protein, carbs, and fat by the quantity eaten (e.g. "2 quả trứng luộc" -> ~100g total, ~155 kcal total).
Return ONLY a JSON object, no markdown, with this exact shape:
{"items":[{"name":string,"grams":number,"calories":number,"protein":number,"carbs":number,"fat":number,"confidence":number}]}
- "name": concise dish name (include quantity if >1, e.g. "Trứng gà luộc (2 quả)") in $language.
- calories in kcal, protein/carbs/fat in grams, for the total portion described.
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

  List<DetectedFood> _parse(String text) {
    var t = text.trim();
    final fence = RegExp(r'```(?:json)?\s*([\s\S]*?)```');
    final m = fence.firstMatch(t);
    if (m != null) t = m.group(1)!.trim();
    final start = t.indexOf(RegExp(r'[\[{]'));
    if (start > 0) t = t.substring(start);
    dynamic decoded;
    try {
      decoded = jsonDecode(t);
    } catch (_) {
      throw GeminiException('Could not parse AI response');
    }
    final List items = decoded is List
        ? decoded
        : (decoded is Map ? (decoded['items'] as List? ?? []) : []);
    return items
        .whereType<Map>()
        .map((e) => DetectedFood.fromJson(e.cast<String, dynamic>()))
        .where((e) => e.name.isNotEmpty)
        .toList();
  }
}
