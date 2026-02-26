import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class AIAnalysisResult {
  final String title;
  final String description;
  final List<String> tags;
  final String category;

  AIAnalysisResult({
    required this.title,
    required this.description,
    required this.tags,
    required this.category,
  });

  factory AIAnalysisResult.fromMap(Map<String, dynamic> map) {
    return AIAnalysisResult(
      title: map['title']?.toString() ?? '',
      description: map['description']?.toString() ?? '',
      tags: (map['tags'] is List) ? List<String>.from(map['tags']) : <String>[],
      category: map['category']?.toString() ?? '',
    );
  }
}

class GeminiService {
  static const String _defaultModel = 'gemini-2.5-flash-lite';
  static const String _baseUrl =
      'https://generativelanguage.googleapis.com/v1beta';
  static const int _maxRetries = 2;
  static const Duration _retryDelay = Duration(seconds: 2);

  // --- API Key ---

  static Future<String?> getApiKey() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('gemini_api_key');
  }

  static Future<void> saveApiKey(String key) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('gemini_api_key', key);
  }

  // --- Model Selection ---

  static Future<String> getModel() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('gemini_model') ?? _defaultModel;
  }

  static Future<void> saveModel(String model) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('gemini_model', model);
  }

  /// Fetch available generative models from the Gemini API.
  /// Returns a list of model IDs (e.g. 'gemini-2.5-flash-lite').
  static Future<List<String>> fetchAvailableModels() async {
    final apiKey = await getApiKey();
    if (apiKey == null || apiKey.isEmpty) {
      throw Exception('API key not set. Please add your Gemini API key first.');
    }

    final response = await http
        .get(Uri.parse('$_baseUrl/models?key=$apiKey'))
        .timeout(const Duration(seconds: 15));

    if (response.statusCode != 200) {
      throw Exception('Failed to fetch models (HTTP ${response.statusCode})');
    }

    final json = jsonDecode(response.body);
    final models = json['models'] as List? ?? [];

    // Filter to models that support generateContent
    return models
        .where((m) {
          final methods = m['supportedGenerationMethods'] as List? ?? [];
          return methods.contains('generateContent');
        })
        .map<String>((m) {
          // API returns 'models/gemini-...' — strip the prefix
          final name = m['name']?.toString() ?? '';
          return name.startsWith('models/') ? name.substring(7) : name;
        })
        .where((name) => name.isNotEmpty)
        .toList();
  }

  /// Get the currently selected model name for API calls.
  static Future<String> _getModelName() async {
    return await getModel();
  }

  /// Extract the response text from API response JSON
  static String? _extractText(Map<String, dynamic> rJson) {
    return rJson['candidates']?[0]?['content']?['parts']?[0]?['text'];
  }

  /// Parse a single JSON object from text (handles markdown fences, arrays, etc.)
  static AIAnalysisResult? _parseSingle(String? text) {
    if (text == null || text.trim().isEmpty) return null;
    try {
      // Strip markdown code fences if present
      String clean = text
          .replaceAll(RegExp(r'```json\s*'), '')
          .replaceAll(RegExp(r'```\s*'), '')
          .trim();

      final decoded = jsonDecode(clean);

      // If model returned an array, take the first element
      if (decoded is List && decoded.isNotEmpty) {
        return AIAnalysisResult.fromMap(decoded[0] as Map<String, dynamic>);
      }
      if (decoded is Map<String, dynamic>) {
        return AIAnalysisResult.fromMap(decoded);
      }
    } catch (e) {
      // Fallback: try to extract JSON object with regex
      try {
        final match = RegExp(r'\{[^{}]*"title"[^{}]*\}').firstMatch(text);
        if (match != null) {
          return AIAnalysisResult.fromMap(
            jsonDecode(match.group(0)!) as Map<String, dynamic>,
          );
        }
      } catch (_) {}
      debugPrint(
        "Gemini parse error: $e for text: ${text.substring(0, text.length > 200 ? 200 : text.length)}",
      );
    }
    return null;
  }

  /// Analyze a single bookmark (with retry)
  static Future<AIAnalysisResult?> analyzeBookmark(
    String url, {
    String? userTitle,
  }) async {
    final apiKey = await getApiKey();
    if (apiKey == null || apiKey.isEmpty) {
      throw Exception("Gemini API Key not found. Please set it in Settings.");
    }

    final prompt =
        '''
Analyze this URL. URL: $url  Title Hint: ${userTitle ?? 'None'}
Generate: title, description (1 sentence), up to 3 tags (lowercase), category.
Return ONLY a JSON object: {"title":"","description":"","tags":[""],"category":""}
''';

    final body = jsonEncode({
      'contents': [
        {
          'parts': [
            {'text': prompt},
          ],
        },
      ],
    });

    for (int attempt = 0; attempt <= _maxRetries; attempt++) {
      try {
        final response = await http
            .post(
              Uri.parse(
                '$_baseUrl/models/${await _getModelName()}:generateContent?key=$apiKey',
              ),
              headers: {'Content-Type': 'application/json'},
              body: body,
            )
            .timeout(const Duration(seconds: 30));

        if (response.statusCode != 200) {
          throw Exception("API error ${response.statusCode}");
        }

        final rJson = jsonDecode(response.body);
        final text = _extractText(rJson);
        final result = _parseSingle(text);
        if (result != null) return result;
        throw Exception(
          "Could not parse: ${text?.substring(0, (text.length > 100 ? 100 : text.length))}",
        );
      } catch (e) {
        debugPrint("Gemini attempt ${attempt + 1}: $e");
        if (attempt < _maxRetries) {
          await Future.delayed(_retryDelay);
        } else {
          return null;
        }
      }
    }
    return null;
  }

  /// Batch analyze multiple bookmarks in ONE prompt
  static Future<List<AIAnalysisResult?>> batchAnalyze(
    List<({String url, String? title})> items,
  ) async {
    final apiKey = await getApiKey();
    if (apiKey == null || apiKey.isEmpty) {
      return List.filled(items.length, null);
    }
    if (items.isEmpty) return [];

    // Build a single prompt with all URLs
    final urlList = StringBuffer();
    for (int i = 0; i < items.length; i++) {
      urlList.writeln(
        '${i + 1}. URL: ${items[i].url} | Title hint: ${items[i].title ?? "None"}',
      );
    }

    final prompt =
        '''
Analyze ALL ${items.length} URLs below. For each, generate: title, description (max 1 sentence), up to 3 tags (lowercase single words), category.

$urlList

Return a JSON array with exactly ${items.length} objects in order:
[{"title":"","description":"","tags":[""],"category":""}, ...]
Return ONLY the JSON array.
''';

    final body = jsonEncode({
      'contents': [
        {
          'parts': [
            {'text': prompt},
          ],
        },
      ],
    });

    for (int attempt = 0; attempt <= _maxRetries; attempt++) {
      try {
        debugPrint(
          "Gemini batch: ${items.length} URLs in one prompt (attempt ${attempt + 1})",
        );
        final response = await http
            .post(
              Uri.parse(
                '$_baseUrl/models/${await _getModelName()}:generateContent?key=$apiKey',
              ),
              headers: {'Content-Type': 'application/json'},
              body: body,
            )
            .timeout(const Duration(seconds: 120));

        if (response.statusCode != 200) {
          throw Exception("API error ${response.statusCode}: ${response.body}");
        }

        final rJson = jsonDecode(response.body);
        final text = _extractText(rJson);
        if (text == null) throw Exception("No response text");

        // Strip markdown fences and parse JSON array
        String clean = text
            .replaceAll(RegExp(r'```json\s*'), '')
            .replaceAll(RegExp(r'```\s*'), '')
            .trim();

        final decoded = jsonDecode(clean);
        final List rawList = (decoded is List) ? decoded : [decoded];

        final List<AIAnalysisResult?> results = [];
        for (int i = 0; i < items.length; i++) {
          if (i < rawList.length && rawList[i] is Map<String, dynamic>) {
            results.add(AIAnalysisResult.fromMap(rawList[i]));
          } else {
            results.add(null);
          }
        }

        final successCount = results.where((r) => r != null).length;
        debugPrint("Gemini batch: got $successCount/${items.length} results");
        return results;
      } catch (e) {
        debugPrint("Gemini batch attempt ${attempt + 1} failed: $e");
        if (attempt < _maxRetries) {
          debugPrint("Retrying in 1 minute...");
          await Future.delayed(_retryDelay);
        } else {
          debugPrint("All retries exhausted, skipping batch.");
          return List.filled(items.length, null);
        }
      }
    }
    return List.filled(items.length, null);
  }
}
