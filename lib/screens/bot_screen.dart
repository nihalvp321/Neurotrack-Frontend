import 'package:flutter/material.dart';
import 'dart:async' as async_timer;
import 'package:google_fonts/google_fonts.dart';
import 'package:shimmer/shimmer.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../theme/app_colors.dart';
import '../services/chat_service.dart';

class BotScreen extends StatefulWidget {
  final String? initialMessage;
  const BotScreen({super.key, this.initialMessage});

  @override
  State<BotScreen> createState() => _BotScreenState();
}

class _BotScreenState extends State<BotScreen> {
  final List<Map<String, dynamic>> _messages = [];
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final ChatService _chatService = ChatService();

  bool _isTyping = false;
  bool _stopGeneration = false;
  bool _showScrollToBottom = false;
  int _statusIndex = 0;

  final List<String> _statusMessages = [
    "Analyzing your biomarkers...",
    "Reviewing motor patterns...",
    "Calculating risk scores...",
    "Drafting clinical insights...",
    "Almost there...",
  ];
  async_timer.Timer? _statusTimer;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_scrollListener);
    _loadLocalMessages();

    if (widget.initialMessage != null) {
      _startNewSession(initialUserMsg: widget.initialMessage);
    }
  }

  Future<void> _loadLocalMessages() async {
    final prefs = await SharedPreferences.getInstance();
    final String? messagesJson = prefs.getString('local_chat_history');
    if (messagesJson != null && _messages.isEmpty) {
      setState(() {
        _messages.addAll(
          List<Map<String, dynamic>>.from(jsonDecode(messagesJson)),
        );
      });
      _scrollToBottom(force: true);
    }
  }

  Future<void> _saveLocalMessages() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('local_chat_history', jsonEncode(_messages));
  }

  @override
  void dispose() {
    _scrollController.removeListener(_scrollListener);
    _scrollController.dispose();
    _controller.dispose();
    _statusTimer?.cancel();
    super.dispose();
  }

  Future<void> _startNewSession({String? initialUserMsg}) async {
    setState(() {
      _messages.clear();
      _isTyping = true;
    });
    await _saveLocalMessages(); // Clear local storage

    if (mounted) {
      setState(() {
        if (initialUserMsg != null) {
          _messages.add({'text': initialUserMsg, 'isBot': false});
          _sendMessage(initialUserMsg);
        } else {
          _isTyping = false;
          _messages.add({
            'text':
                'Hello! I am Neurotrack Bot. New session started. How can I help?',
            'isBot': true,
          });
          _saveLocalMessages();
        }
      });
    }
  }

  void _scrollListener() {
    if (_scrollController.hasClients) {
      final isAtBottom =
          _scrollController.position.pixels >=
          _scrollController.position.maxScrollExtent - 100;
      if (isAtBottom != !_showScrollToBottom) {
        setState(() {
          _showScrollToBottom = !isAtBottom;
        });
      }
    }
  }

  void _scrollToBottom({bool force = false}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        final maxScroll = _scrollController.position.maxScrollExtent;
        final currentScroll = _scrollController.position.pixels;
        if (force || maxScroll - currentScroll < 200) {
          _scrollController.animateTo(
            maxScroll,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOut,
          );
        }
      }
    });
  }

  Future<void> _simulateTyping(String fullText) async {
    setState(() {
      _messages.add({'text': '', 'isBot': true});
    });

    final lastIndex = _messages.length - 1;
    String currentText = '';
    int step = fullText.length > 500 ? 15 : 8;

    for (int i = 0; i < fullText.length; i += step) {
      if (!mounted || _stopGeneration) break;
      await Future.delayed(const Duration(milliseconds: 1));
      int end = (i + step < fullText.length) ? i + step : fullText.length;
      currentText += fullText.substring(i, end);
      setState(() {
        _messages[lastIndex]['text'] = currentText;
      });
      _scrollToBottom();
    }
    
    setState(() {
      _isTyping = false;
      _stopGeneration = false;
    });
    _saveLocalMessages();
  }

  Future<void> _sendMessage([String? overrideText]) async {
    final text = overrideText ?? _controller.text.trim();
    final isManual = overrideText == null;
    if (text.isEmpty || (isManual && _isTyping)) return;

    setState(() {
      _isTyping = true;
      _stopGeneration = false;
      if (isManual) {
        _messages.add({'text': text, 'isBot': false});
        _controller.clear();
      }

      _statusIndex = 0;
    });
    _saveLocalMessages();

    _scrollToBottom(force: true);

    _statusTimer = async_timer.Timer.periodic(const Duration(seconds: 3), (
      timer,
    ) {
      if (mounted) {
        setState(() {
          _statusIndex = (_statusIndex + 1) % _statusMessages.length;
        });
      }
    });

    try {
      // Pass the LAST 10 messages for deeper memory context
      List<Map<String, String>> historyForApi = _messages
          .where((m) => m['text'] != null && (m['text'] as String).isNotEmpty)
          .map(
            (m) => {
              'role': m['isBot'] ? 'bot' : 'user',
              'text': m['text'] as String,
            },
          )
          .toList();

      // Take last 10 to keep it efficient and stay within token limits
      if (historyForApi.length > 10) {
        historyForApi = historyForApi.sublist(historyForApi.length - 10);
      }

      final response = await _chatService.sendMessage(
        text,
        history: historyForApi,
      );
      _statusTimer?.cancel();
      if (!mounted || _stopGeneration) return;

      setState(() {
        _isTyping = false;
      });
      await _simulateTyping(response);
    } catch (e) {
      _statusTimer?.cancel();
      if (!mounted) return;
      setState(() {
        _isTyping = false;
        _messages.add({
          'text': 'I am currently having a connection issue. Please try again.',
          'isBot': true,
        });
      });
      _saveLocalMessages();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text(
          'Neurotrack Bot',
          style: TextStyle(
            fontWeight: FontWeight.w900,
            color: AppColors.deepViolet,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(
              Icons.add_comment_rounded,
              color: AppColors.vibrantPink,
            ),
            onPressed: () => _startNewSession(),
            tooltip: 'New Chat',
          ),
        ],
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
      ),

      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              controller: _scrollController,
              padding: const EdgeInsets.all(20),
              itemCount: _messages.length + (_isTyping ? 1 : 1),
              itemBuilder: (context, index) {
                if (index == _messages.length) {
                  if (_isTyping) return _buildTypingIndicator();
                  return const SizedBox(height: 100);
                }
                final msg = _messages[index];
                return _buildMessageBubble(msg['text'], msg['isBot']);
              },
            ),
          ),
          _buildInputArea(),
        ],
      ),
      floatingActionButton: AnimatedOpacity(
        opacity: _showScrollToBottom ? 1.0 : 0.0,
        duration: const Duration(milliseconds: 300),
        child: _showScrollToBottom
            ? Padding(
                padding: const EdgeInsets.only(bottom: 110),
                child: GestureDetector(
                  onTap: () => _scrollToBottom(force: true),
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.vibrantPink.withOpacity(0.9),
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.1),
                          blurRadius: 8,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.keyboard_arrow_down_rounded,
                      color: Colors.white,
                      size: 24,
                    ),
                  ),
                ),
              )
            : const SizedBox.shrink(),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
    );
  }

  Widget _buildMessageBubble(String text, bool isBot) {
    return Align(
      alignment: isBot ? Alignment.centerLeft : Alignment.centerRight,
      child: Container(
        margin: const EdgeInsets.only(bottom: 15),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.75,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        decoration: BoxDecoration(
          color: isBot
              ? AppColors.softLavender.withOpacity(0.3)
              : AppColors.deepViolet,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(20),
            topRight: const Radius.circular(20),
            bottomLeft: Radius.circular(isBot ? 0 : 20),
            bottomRight: Radius.circular(isBot ? 20 : 0),
          ),
        ),
        child: MarkdownBody(
          data: text,
          styleSheet: MarkdownStyleSheet(
            p: TextStyle(
              color: isBot ? AppColors.deepViolet : Colors.white,
              fontWeight: FontWeight.w500,
              fontSize: 14,
            ),
            strong: TextStyle(
              color: isBot ? AppColors.deepViolet : Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTypingIndicator() {
    return Align(
      alignment: Alignment.centerLeft,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 10, bottom: 5),
            child: Text(
              _statusMessages[_statusIndex],
              style: GoogleFonts.outfit(
                color: Colors.grey[600],
                fontSize: 12,
                fontStyle: FontStyle.italic,
              ),
            ),
          ),
          Container(
            margin: const EdgeInsets.only(bottom: 15),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.softLavender.withOpacity(0.2),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(20),
                topRight: Radius.circular(20),
                bottomRight: Radius.circular(20),
              ),
            ),
            child: Shimmer.fromColors(
              baseColor: AppColors.deepViolet.withOpacity(0.3),
              highlightColor: AppColors.vibrantPink.withOpacity(0.2),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: List.generate(
                  3,
                  (index) => Container(
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    width: 6,
                    height: 6,
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInputArea() {
    return Container(
      padding: const EdgeInsets.only(left: 20, right: 20, top: 15, bottom: 105),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Colors.grey.withOpacity(0.1))),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 10,
            offset: const Offset(0, -5),
          ),
        ],
      ),
      child: SafeArea(
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _controller,
                minLines: 1,
                maxLines: 5,
                decoration: InputDecoration(
                  hintText: 'Type a message...',
                  hintStyle: TextStyle(color: Colors.grey.shade400),
                  filled: true,
                  fillColor: AppColors.softLavender.withOpacity(0.2),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(25),
                    borderSide: BorderSide.none,
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 12,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            GestureDetector(
              onTap: () {
                if (_isTyping) {
                  setState(() {
                    _stopGeneration = true;
                    _isTyping = false;
                    _statusTimer?.cancel();
                  });
                } else {
                  _sendMessage();
                }
              },
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _isTyping ? Colors.red : AppColors.vibrantPink,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  _isTyping ? Icons.stop_rounded : Icons.send_rounded,
                  color: Colors.white,
                  size: 20,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
