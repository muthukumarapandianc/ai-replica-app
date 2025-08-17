import 'package:flutter/material.dart';
import '../services/chat_api.dart';

class ChatMessage {
  final String role; // 'user' or 'assistant'
  final String content;
  ChatMessage({required this.role, required this.content});
}

class ChatController with ChangeNotifier {
  final ChatApi api;
  final List<ChatMessage> _messages = [];
  bool _isSending = false;

  ChatController({ChatApi? api}) : api = api ?? ChatApi();

  List<ChatMessage> get messages => List.unmodifiable(_messages);
  bool get isSending => _isSending;

  void addUser(String text) {
    _messages.add(ChatMessage(role: 'user', content: text));
    notifyListeners();
  }

  Future<void> send(String text) async {
    if (text.trim().isEmpty) return;
    addUser(text);
    _isSending = true;
    notifyListeners();
    try {
      final res = await api.ask(text);
      final answer = (res['answer'] ?? '').toString();
      _messages.add(ChatMessage(role: 'assistant', content: answer.isEmpty ? '(no answer)' : answer));
    } catch (e) {
      _messages.add(ChatMessage(role: 'assistant', content: 'Error: $e'));
    } finally {
      _isSending = false;
      notifyListeners();
    }
  }
}
