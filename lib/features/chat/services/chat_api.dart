import 'dart:async'; // <-- add this
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// Set this to your Mac's LAN IP and port
const String kRagApiBaseLan = 'http://192.168.1.32:8010';

String get _defaultBase {
  if (kIsWeb) return kRagApiBaseLan;
  if (Platform.isAndroid) return kRagApiBaseLan; // force LAN for real device
  return kRagApiBaseLan;
}

class ChatApi {
  final http.Client _client;
  final String baseUrl;

  ChatApi({http.Client? client, String? base})
      : _client = client ?? http.Client(),
        baseUrl = base ?? _defaultBase;

  Future<bool> isAlive({Duration timeout = const Duration(seconds: 5)}) async {
    try {
      final resp = await _client
          .get(Uri.parse('$baseUrl/health'))
          .timeout(timeout);
      return resp.statusCode == 200;
    } on SocketException {
      return false;
    } on HttpException {
      return false;
    } on TlsException {
      return false;
    } on TimeoutException {
      return false;
    }
  }

  /// Returns assistant answer, throws with human-readable errors.
  Future<String> ask(String question, {int? topK}) async {
    final ok = await isAlive();
    if (!ok) {
      throw Exception(
        'RAG API is not reachable at $baseUrl. '
        'Ensure the server is running and phone & Mac are on the same Wi-Fi.',
      );
    }

    final uri = Uri.parse('$baseUrl/chat');
    final body = <String, dynamic>{
      'query': question,
      'question': question,
      if (topK != null) 'top_k': topK,
    };

    try {
      final resp = await _client
          .post(
            uri,
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 60));

      if (resp.statusCode < 200 || resp.statusCode >= 300) {
        throw Exception('Chat API ${resp.statusCode}: ${resp.body}');
      }

      try {
        final data = jsonDecode(resp.body);
        final answer = data['answer'] ?? data['text'] ?? data['response'];
        if (answer is String && answer.isNotEmpty) return answer;
        return data.toString();
      } catch (_) {
        return resp.body;
      }
    } on SocketException catch (e) {
      throw Exception(
        'Network error to $baseUrl: ${e.osError?.message ?? e.message}. '
        'Check IP/port and macOS firewall.',
      );
    } on TimeoutException {
      throw Exception(
        'Timeout talking to $baseUrl. '
        'If the LLM is loading or slow, increase timeout or use a smaller model.',
      );
    }
  }

  void close() => _client.close();
}
