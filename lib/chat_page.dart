import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class ChatPage extends StatefulWidget {
  final String myName;
  final String myEmail;

  final String peerName;
  final String peerEmail;

  const ChatPage({
    Key? key,
    required this.myName,
    required this.myEmail,
    required this.peerName,
    required this.peerEmail,
  }) : super(key: key);

  @override
  _ChatPageState createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final storage = const FlutterSecureStorage();
  final TextEditingController messageCtrl = TextEditingController();

  List<Map<String, dynamic>> messages = [];

  late String chatKey; // unique key for 1-to-1 conversation

  Uint8List? _peerAvatarBytes;
  Uint8List? _myAvatarBytes;

  @override
  void initState() {
    super.initState();
    chatKey = _generateChatKey(widget.myEmail, widget.peerEmail);
    _loadAvatars();
    loadMessages();
  }

  /// Create a deterministic chat key
  String _generateChatKey(String a, String b) {
    final list = [a, b]..sort(); // ensures same ordering always
    return "chat_${list[0]}_${list[1]}";
  }

  /// Load previous conversation (if exists)
  Future<void> loadMessages() async {
    final stored = await storage.read(key: chatKey);
    if (stored != null) {
      try {
        final List decoded = jsonDecode(stored);
        setState(() {
          messages = decoded.map((msg) => Map<String, dynamic>.from(msg)).toList();
        });
      } catch (_) {
        // ignore parse errors
      }
    }
  }

  /// Save to secure storage
  Future<void> saveMessages() async {
    await storage.write(key: chatKey, value: jsonEncode(messages));
  }

  /// Send message (includes avatarBase64 snapshot so avatar persists)
  void sendMessage() {
    if (messageCtrl.text.trim().isEmpty) return;

    String? avatarBase64;
    if (_myAvatarBytes != null) {
      avatarBase64 = base64Encode(_myAvatarBytes!);
    }

    final newMsg = {
      "sender": widget.myEmail,
      "text": messageCtrl.text.trim(),
      "time": DateTime.now().toIso8601String(),
      // optional: include avatar snapshot
      if (avatarBase64 != null) "avatar": avatarBase64,
    };

    setState(() {
      messages.add(newMsg);
    });

    messageCtrl.clear();
    saveMessages();
  }

  /// Load avatars for both peer and current user from secure storage
  Future<void> _loadAvatars() async {
    try {
      final peerKey = 'profile_image_base64_${widget.peerEmail}';
      final myKey = 'profile_image_base64_${widget.myEmail}';

      final peerBase64 = await storage.read(key: peerKey);
      final myBase64 = await storage.read(key: myKey);

      if (peerBase64 != null && peerBase64.isNotEmpty) {
        try {
          final bytes = base64Decode(peerBase64);
          if (mounted) setState(() => _peerAvatarBytes = bytes);
        } catch (_) {
          // ignore decode error
        }
      }

      if (myBase64 != null && myBase64.isNotEmpty) {
        try {
          final bytes = base64Decode(myBase64);
          if (mounted) setState(() => _myAvatarBytes = bytes);
        } catch (_) {
          // ignore decode error
        }
      }
    } catch (e) {
      // ignore storage errors
    }
  }

  /// Build avatar widget from either the message's embedded avatar or the cached bytes
  Widget _smallAvatarForMessage(Map msg, bool isMe, double radius) {
    String? msgAvatarBase64 = msg['avatar'];
    Uint8List? bytesFromMsg;
    try {
      if (msgAvatarBase64 != null && msgAvatarBase64.isNotEmpty) {
        bytesFromMsg = base64Decode(msgAvatarBase64);
      }
    } catch (_) {
      bytesFromMsg = null;
    }

    final fallbackBytes = isMe ? _myAvatarBytes : _peerAvatarBytes;

    if (bytesFromMsg != null) {
      return CircleAvatar(radius: radius, backgroundImage: MemoryImage(bytesFromMsg), backgroundColor: Colors.transparent);
    } else if (fallbackBytes != null) {
      return CircleAvatar(radius: radius, backgroundImage: MemoryImage(fallbackBytes), backgroundColor: Colors.transparent);
    } else {
      final letter = (isMe ? widget.myName : widget.peerName);
      return CircleAvatar(
        radius: radius,
        backgroundColor: Colors.grey[400],
        child: Text(
          letter.isNotEmpty ? letter[0].toUpperCase() : "?",
          style: const TextStyle(color: Colors.white, fontSize: 14),
        ),
      );
    }
  }

  /// Nice styled chat bubble with avatar for both sides
  Widget _buildMessageBubble(Map msg) {
    final bool isMe = msg["sender"] == widget.myEmail;

    final bubble = Container(
      padding: const EdgeInsets.all(12),
      constraints: const BoxConstraints(maxWidth: 260),
      decoration: BoxDecoration(
        color: isMe ? const Color(0xFF6366F1) : Colors.grey[300],
        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(14),
          topRight: const Radius.circular(14),
          bottomLeft: Radius.circular(isMe ? 14 : 0),
          bottomRight: Radius.circular(isMe ? 0 : 14),
        ),
      ),
      child: Text(
        msg["text"] ?? "",
        style: TextStyle(
          color: isMe ? Colors.white : Colors.black87,
          fontSize: 15,
        ),
      ),
    );

    // avatar widget (reads from message snapshot or cached avatar)
    final avatarWidget = _smallAvatarForMessage(msg, isMe, 16);

    if (isMe) {
      // Right-aligned: bubble then avatar
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.end,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            // bubble
            Flexible(child: bubble),
            const SizedBox(width: 8),
            avatarWidget,
          ],
        ),
      );
    } else {
      // Left-aligned: avatar then bubble
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            avatarWidget,
            const SizedBox(width: 8),
            Flexible(child: bubble),
          ],
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF2F3F7),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0.8,
        title: Row(
          children: [
            // show peer avatar if available
            _peerAvatarBytes != null
                ? CircleAvatar(
                    radius: 20,
                    backgroundImage: MemoryImage(_peerAvatarBytes!),
                    backgroundColor: Colors.transparent,
                  )
                : CircleAvatar(
                    radius: 20,
                    backgroundColor: Colors.grey[400],
                    child: Text(
                      widget.peerName.isNotEmpty ? widget.peerName[0].toUpperCase() : "?",
                      style: const TextStyle(color: Colors.white),
                    ),
                  ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                widget.peerName,
                style: const TextStyle(color: Colors.black, fontWeight: FontWeight.w600),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        foregroundColor: Colors.black,
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              reverse: false,
              itemCount: messages.length,
              padding: const EdgeInsets.symmetric(vertical: 10),
              itemBuilder: (context, index) {
                final msg = messages[index];
                return _buildMessageBubble(msg);
              },
            ),
          ),

          // ---------- NOW INPUT BOX ----------
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            color: Colors.white,
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: messageCtrl,
                    decoration: InputDecoration(
                      hintText: "Type your message...",
                      filled: true,
                      fillColor: const Color(0xFFF2F3F7),
                      contentPadding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(30),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: sendMessage,
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: const BoxDecoration(
                      color: Color(0xFF6366F1),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.send, color: Colors.white, size: 22),
                  ),
                ),
              ],
            ),
          )
        ],
      ),
    );
  }
}
