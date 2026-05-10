import 'dart:convert';
import 'dart:async';
import 'package:http/http.dart' as http;
import 'package:flutter_dotenv/flutter_dotenv.dart';

class ChatService {
  static final String _apiKey = dotenv.env['OPENROUTER_API_KEY'] ?? '';

  static const List<String> _models = [
    'google/gemma-4-31b-it:free',
    'nvidia/nemotron-3-nano-30b-a3b:free',
    'meta-llama/llama-3.1-8b-instruct:free',
    'openrouter/free',
  ];

  static const String _baseUrl =
      'https://openrouter.ai/api/v1/chat/completions';

  Future<String> sendMessage(
    String message, {
    List<Map<String, String>> history = const [],
  }) async {
    return _sendWithRetry(message, history: history);
  }

  Future<String> _sendWithRetry(
    String message, {
    List<Map<String, String>> history = const [],
    int attempt = 0,
  }) async {
    final currentModel = _models[attempt % _models.length];

    try {
      print(
        '[ChatService] Attempt ${attempt + 1}: Fetching response using $currentModel...',
      );

      // Build context from history
      List<Map<String, String>> apiMessages = [
        {
          'role': 'user',
          'content':
              'SYSTEM INSTRUCTION: You are Neurotrack Bot for Parkinson\'s. Biomarkers: Voice, Spiral, Tremor, Gait. '
              'If the user asks to analyze results, provide a DETAILED and clear breakdown of the risk levels (High >60%, Moderate 30-60%, Low <30%) and suggest specific exercises. '
              'For general chat, be brief. Max 3 paragraphs. Refuse non-Parkinson\'s topics. '
              'IMPORTANT: Respond ONLY in English. Do not use any other languages.',
        },
      ];

      // Add last 5 messages for memory (to keep it fast and avoid token limits)
      int historyCount = history.length > 5 ? 5 : history.length;
      for (int i = history.length - historyCount; i < history.length; i++) {
        apiMessages.add({
          'role': history[i]['role'] == 'bot' ? 'assistant' : 'user',
          'content': history[i]['text'] ?? '',
        });
      }

      // Add current message
      apiMessages.add({'role': 'user', 'content': message});

      final response = await http
          .post(
            Uri.parse(_baseUrl),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $_apiKey',
              'HTTP-Referer': 'https://neurotrack.ai',
              'X-Title': 'Neurotrack App',
            },
            body: jsonEncode({
              'model': currentModel,
              'messages': apiMessages,
              'temperature': 0.7,
              'max_tokens': 800,
            }),
          )
          .timeout(const Duration(seconds: 60));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['choices'] != null && data['choices'].isNotEmpty) {
          final text = data['choices'][0]['message']['content'];
          if (text != null && text.trim().isNotEmpty) {
            return text.trim();
          }
        }
        return _sendWithRetry(message, history: history, attempt: attempt + 1);
      } else {
        if (attempt < _models.length - 1) {
          int waitTime = (response.statusCode == 429) ? 2 : 0;
          if (waitTime > 0) await Future.delayed(Duration(seconds: waitTime));
          return _sendWithRetry(
            message,
            history: history,
            attempt: attempt + 1,
          );
        }
        return 'Connection issue (Error ${response.statusCode})';
      }
    } on TimeoutException {
      if (attempt < _models.length - 1)
        return _sendWithRetry(message, history: history, attempt: attempt + 1);
      return 'The connection timed out. Please check your internet.';
    } catch (e) {
      if (attempt < _models.length - 1)
        return _sendWithRetry(message, history: history, attempt: attempt + 1);
      return 'Connection error occurred.';
    }
  }
}
