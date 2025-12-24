import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'config.dart';

class ChatbotPage extends StatefulWidget {
  final String userName;
  final String userEmail;

  const ChatbotPage({
    Key? key,
    required this.userName,
    required this.userEmail,
  }) : super(key: key);

  @override
  _ChatbotPageState createState() => _ChatbotPageState();
}

class _ChatbotPageState extends State<ChatbotPage>
    with SingleTickerProviderStateMixin {
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final List<Map<String, String>> _messages = [];
  bool _isWaiting = false;

  // Controller for dot typing animation
  late final AnimationController _dotsController;

  @override
  void initState() {
    super.initState();

    _dotsController =
        AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))
          ..repeat();

    // Initial greeting message
    final greeting = "Hello ${widget.userName}! 👋 "
        "I'm the Kristu Jayanti College virtual assistant. "
        "Ask me about courses, admissions, campus facilities, or events!";
    _messages.add({"role": "bot", "content": greeting});

    // Scroll to bottom on first frame
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom(animated: false));
  }

  @override
  void dispose() {
    _dotsController.dispose();
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> sendMessage(String text) async {
    if (text.trim().isEmpty) return;

    setState(() {
      // Add user message with a unique id-like key can be managed by index
      _messages.add({"role": "user", "content": text});
      _isWaiting = true;
      // add a typing placeholder (role: typing)
      _messages.add({"role": "typing", "content": ""});
    });

    _controller.clear();
    _scrollToBottom();

    try {
      var url = Uri.parse(AppConfig.endpoint("/chatbot"));
      final response = await http.post(
        url,
        headers: {"Content-Type": "application/json"},
        body: json.encode({
          "query": text,
          "user": widget.userName,
          "email": widget.userEmail,
        }),
      );

      String reply;
      if (response.statusCode == 200) {
        final decoded = json.decode(response.body);
        reply = decoded["answer"] ?? "No reply from bot.";
      } else {
        reply = "Error: Unable to reach chatbot (status ${response.statusCode}).";
      }

      // Replace typing placeholder with bot reply
      setState(() {
        final typingIndex = _messages.indexWhere((m) => m["role"] == "typing");
        if (typingIndex != -1) {
          _messages.removeAt(typingIndex);
        }
        _messages.add({"role": "bot", "content": reply});
        _isWaiting = false;
      });
      _scrollToBottom();
    } catch (e) {
      setState(() {
        final typingIndex = _messages.indexWhere((m) => m["role"] == "typing");
        if (typingIndex != -1) _messages.removeAt(typingIndex);
        _messages.add({
          "role": "bot",
          "content": "Server error. Please try again later."
        });
        _isWaiting = false;
      });
      _scrollToBottom();
    }
  }

  // smooth scroll helper
  void _scrollToBottom({bool animated = true}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        final target = _scrollController.position.maxScrollExtent;
        if (animated) {
          _scrollController.animateTo(
            target,
            duration: const Duration(milliseconds: 350),
            curve: Curves.easeOut,
          );
        } else {
          _scrollController.jumpTo(target);
        }
      }
    });
  }

  Widget _buildMessageBubble(String role, String content, int index) {
    final bool isUser = role == "user";
    final bool isTyping = role == "typing";

    final bubble = Container(
      margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 12),
      padding: isTyping
          ? const EdgeInsets.symmetric(vertical: 12, horizontal: 16)
          : const EdgeInsets.all(14),
      constraints:
          BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.75),
      decoration: BoxDecoration(
        color: isUser ? const Color(0xFF5A7BFF) : Colors.grey[200],
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 8,
            offset: const Offset(0, 3),
          )
        ],
        borderRadius: BorderRadius.circular(20).copyWith(
          bottomLeft: isUser ? const Radius.circular(20) : Radius.zero,
          bottomRight: isUser ? Radius.zero : const Radius.circular(20),
        ),
      ),
      child: isTyping
          ? TypingIndicator(controller: _dotsController, isDark: false)
          : Text(
              content,
              style: TextStyle(
                color: isUser ? Colors.white : Colors.black87,
                fontSize: 16,
              ),
            ),
    );

    // Animated entry: slide & fade
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 350),
      transitionBuilder: (child, animation) {
        final offsetAnim = Tween<Offset>(
                begin: isUser ? const Offset(0.3, 0) : const Offset(-0.3, 0),
                end: Offset.zero)
            .animate(CurvedAnimation(parent: animation, curve: Curves.easeOut));
        final fade = CurvedAnimation(parent: animation, curve: Curves.easeIn);
        return SlideTransition(position: offsetAnim, child: FadeTransition(opacity: fade, child: child));
      },
      child: Align(
        key: ValueKey<int>(index), // helps AnimatedSwitcher track items
        alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
        child: bubble,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // subtle gradient for AppBar to match theme
    return Scaffold(
      appBar: AppBar(
        title: const Text("Support Chatbot"),
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF5A7BFF), Color(0xFF3B61FF)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              controller: _scrollController,
              padding: const EdgeInsets.symmetric(vertical: 12),
              itemCount: _messages.length,
              itemBuilder: (context, index) {
                final msg = _messages[index];
                return _buildMessageBubble(msg["role"]!, msg["content"]!, index);
              },
            ),
          ),
          SafeArea(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              color: Colors.white,
              child: Row(
                children: [
                  Expanded(
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 250),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: Colors.grey[50],
                        borderRadius: BorderRadius.circular(30),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.03),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          )
                        ],
                      ),
                      child: TextField(
                        enabled: !_isWaiting,
                        controller: _controller,
                        textInputAction: TextInputAction.send,
                        decoration: const InputDecoration(
                          hintText: "Type your message...",
                          border: InputBorder.none,
                        ),
                        onSubmitted: (text) {
                          if (text.trim().isNotEmpty && !_isWaiting) {
                            sendMessage(text.trim());
                          }
                        },
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  // send button or progress indicator
                  Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: const LinearGradient(
                          colors: [Color(0xFF5A7BFF), Color(0xFF3B61FF)]),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.12),
                          blurRadius: 6,
                          offset: const Offset(0, 3),
                        )
                      ],
                    ),
                    child: IconButton(
                      iconSize: 20,
                      icon: _isWaiting
                          ? SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.2,
                                valueColor:
                                    AlwaysStoppedAnimation<Color>(Colors.white),
                              ),
                            )
                          : const Icon(Icons.send, color: Colors.white),
                      onPressed: _isWaiting
                          ? null
                          : () {
                              final text = _controller.text.trim();
                              if (text.isNotEmpty) sendMessage(text);
                            },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// A simple 3-dot typing indicator using the provided animation controller.
// isDark controls the dot colors (for dark bubble vs light).
class TypingIndicator extends StatelessWidget {
  final AnimationController controller;
  final bool isDark;

  const TypingIndicator({
    Key? key,
    required this.controller,
    this.isDark = false,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    // staggered animations for 3 dots
    return SizedBox(
      width: 48,
      height: 18,
      child: AnimatedBuilder(
        animation: controller,
        builder: (context, child) {
          final t = controller.value; // 0..1
          // create 3 opacities staggered
          double dotOpacity(int i) {
            final phase = (t + i * 0.2) % 1.0;
            // opacity rises then falls
            return (0.5 + 0.5 * (1 - ((phase - 0.5).abs() * 2))).clamp(0.2, 1.0);
          }

          final color = isDark ? Colors.white : Colors.black54;
          return Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Opacity(opacity: dotOpacity(0), child: _dot(color)),
              const SizedBox(width: 6),
              Opacity(opacity: dotOpacity(1), child: _dot(color)),
              const SizedBox(width: 6),
              Opacity(opacity: dotOpacity(2), child: _dot(color)),
            ],
          );
        },
      ),
    );
  }

  Widget _dot(Color color) {
    return Container(
      width: 8,
      height: 8,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}
