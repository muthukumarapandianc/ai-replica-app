import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// Reuse the same base URL logic you used for ChatApi
const String _lan = 'http://192.168.1.32:8010';
const String _emu = 'http://10.0.2.2:8010';

String get _base {
  if (kIsWeb) return _lan;
  if (Platform.isAndroid) return _emu; // switch to _lan for physical device
  return _lan;
}

class SyncApi {
  final http.Client _client;
  final String baseUrl;
  SyncApi({http.Client? client, String? base})
      : _client = client ?? http.Client(),
        baseUrl = base ?? _base;

  /// Full sync (all collections)
  Future<void> syncAll() async {
    final uri = Uri.parse('$baseUrl/sync');
    final resp = await _client.post(uri,
        headers: {'Content-Type': 'application/json'});
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw Exception('Sync failed: ${resp.statusCode} ${resp.body}');
    }
  }

  /// Targeted sync (only if you enabled it on the server)
  Future<void> syncCollections(List<String> collections) async {
    final uri = Uri.parse('$baseUrl/sync');
    final resp = await _client.post(
      uri,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'collections': collections}),
    );
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw Exception('Sync failed: ${resp.statusCode} ${resp.body}');
    }
  }
}
