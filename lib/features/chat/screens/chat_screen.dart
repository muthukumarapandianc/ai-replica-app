import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../models/chat_message.dart';
import '../services/chat_api.dart';
import '../widgets/chat_bubble.dart';
import '../../settings/controllers/app_settings_controller.dart';

class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({super.key});

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final _controller = TextEditingController();
  final _scroll = ScrollController();
  final _uuid = const Uuid();
  final List<ChatMessage> _messages = [];
  bool _sending = false;
  final _api = ChatApi();

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _sending) return;

    final topK = ref.read(appSettingsProvider).ragTopK;

    setState(() {
      _messages.add(ChatMessage(id: _uuid.v4(), text: text, isUser: true));
      _sending = true;
    });
    _controller.clear();
    _jumpToEndSoon();

    try {
      final answer = await _api.ask(text, topK: topK);
//      final answer = await ChatApi.ask(text, topK: topK);
      setState(() {
        _messages.add(ChatMessage(id: _uuid.v4(), text: answer, isUser: false));
      });
    } catch (e) {
      setState(() {
        _messages.add(ChatMessage(
          id: _uuid.v4(),
          text: "Sorry, chat failed: $e",
          isUser: false,
        ));
      });
    } finally {
      if (mounted) setState(() => _sending = false);
      _jumpToEndSoon();
    }
  }

  void _jumpToEndSoon() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final input = SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _controller,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _send(),
                decoration: const InputDecoration(
                  hintText: "Ask about your accounts…",
                  border: OutlineInputBorder(),
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              icon: _sending
                  ? const SizedBox(
                      width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.send),
              onPressed: _sending ? null : _send,
            ),
          ],
        ),
      ),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Chat')),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              controller: _scroll,
              padding: const EdgeInsets.only(top: 12, bottom: 12),
              itemCount: _messages.length,
              itemBuilder: (context, i) {
                final m = _messages[i];
                return ChatBubble(isUser: m.isUser, text: m.text);
              },
            ),
          ),
          input,
        ],
      ),
    );
  }
}
