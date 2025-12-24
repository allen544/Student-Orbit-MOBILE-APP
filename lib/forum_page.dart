import 'dart:convert';
import 'dart:io';


import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart'; // NEW
import 'config.dart';
import 'public_profile_page.dart'; // <-- new import for public profile view

class ForumPage extends StatefulWidget {
  final String userName;
  final String userEmail;

  ForumPage({required this.userName, required this.userEmail});

  @override
  _ForumPageState createState() => _ForumPageState();
}

class _ForumPageState extends State<ForumPage> {
  List posts = [];
  late String forumUrl;
  String? selectedImageBase64;

  // NEW: secure storage + local avatar cache
  final _storage = const FlutterSecureStorage();
  final Map<String, String> _localAvatars = {}; // email -> base64 string

  @override
  void initState() {
    super.initState();
    forumUrl = AppConfig.endpoint("/forum");
    fetchPosts();
  }

  Future<void> fetchPosts() async {
    final response = await http.get(Uri.parse(forumUrl));
    if (response.statusCode == 200) {
      final data = json.decode(response.body);
      setState(() {
        posts = data["posts"] ?? [];
      });
      await _loadLocalAvatarsForPosts(); // load avatars after posts arrive
    }
  }

  // NEW: for each unique email in posts/replies, load saved avatar from secure storage (if any)
  Future<void> _loadLocalAvatarsForPosts() async {
    final Set<String> emails = {};

    for (var p in posts) {
      if (p != null && p["email"] != null) emails.add(p["email"]);
      final replies = p["replies"] ?? [];
      for (var r in replies) {
        if (r != null && r["email"] != null) emails.add(r["email"]);
        // load nested replies if any
        void collectNested(List nested) {
          for (var nr in nested) {
            if (nr != null && nr["email"] != null) emails.add(nr["email"]);
            if ((nr["replies"] ?? []).isNotEmpty) collectNested(nr["replies"]);
          }
        }

        if ((replies).isNotEmpty) collectNested(replies);
      }
    }

    for (final email in emails) {
      final key = 'profile_image_base64_$email';
      if (!_localAvatars.containsKey(email)) {
        final saved = await _storage.read(key: key);
        if (saved != null && saved.isNotEmpty) {
          _localAvatars[email] = saved;
        }
      }
    }

    // trigger UI update
    if (mounted) setState(() {});
  }

  Future<void> createPost(String content) async {
    final response = await http.post(
      Uri.parse(forumUrl),
      headers: {"Content-Type": "application/json"},
      body: json.encode({
        "author": widget.userName,
        "email": widget.userEmail,
        "content": content,
        "image": selectedImageBase64
      }),
    );
    if (response.statusCode == 201) {
      setState(() => selectedImageBase64 = null);
      await fetchPosts();
    }
  }

  Future<void> toggleLike(String postId, bool alreadyLiked) async {
    final endpoint = "${AppConfig.endpoint("/forum/like")}/$postId";
    final response = await http.post(
      Uri.parse(endpoint),
      headers: {"Content-Type": "application/json"},
      body: json.encode({"email": widget.userEmail}),
    );
    if (response.statusCode == 200) fetchPosts();
  }

  Future<void> addReply(String postId, String content, {String? parentReplyId}) async {
    await http.post(
      Uri.parse("${AppConfig.endpoint("/forum/reply")}/$postId"),
      headers: {"Content-Type": "application/json"},
      body: json.encode({
        "author": widget.userName,
        "email": widget.userEmail,
        "content": content,
        "parentReplyId": parentReplyId
      }),
    );
    fetchPosts();
  }

  Future<void> deletePost(String postId) async {
    await http.delete(
      Uri.parse("${AppConfig.endpoint("/forum")}/$postId"),
      headers: {"Content-Type": "application/json"},
      body: json.encode({"email": widget.userEmail}),
    );
    fetchPosts();
  }

  Future<void> deleteReply(String postId, String replyId) async {
    await http.delete(
      Uri.parse("${AppConfig.endpoint("/forum/reply")}/$postId/$replyId"),
      headers: {"Content-Type": "application/json"},
      body: json.encode({"email": widget.userEmail}),
    );
    fetchPosts();
  }

  Future<void> pickImage() async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(source: ImageSource.gallery);
    if (pickedFile != null) {
      final bytes = await File(pickedFile.path).readAsBytes();
      setState(() {
        selectedImageBase64 = base64Encode(bytes);
      });
    }
  }

  void showNewPostDialog() {
    TextEditingController contentCtrl = TextEditingController();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
          left: 24,
          right: 24,
          top: 24,
        ),
        child: StatefulBuilder(
          builder: (context, setState) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 4,
                    height: 24,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF6366F1), Color(0xFF8B5CF6)],
                      ),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Text(
                    "Create Post",
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF1F2937),
                      letterSpacing: -0.5,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close, color: Color(0xFF6B7280)),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Container(
                decoration: BoxDecoration(
                  color: const Color(0xFFF9FAFB),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFE5E7EB)),
                ),
                child: TextField(
                  controller: contentCtrl,
                  maxLines: 5,
                  decoration: const InputDecoration(
                    hintText: "What's on your mind?",
                    hintStyle: TextStyle(color: Color(0xFF9CA3AF)),
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.all(16),
                  ),
                  style: const TextStyle(
                    fontSize: 15,
                    color: Color(0xFF1F2937),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              if (selectedImageBase64 != null)
                Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: Image.memory(
                        base64Decode(selectedImageBase64!),
                        height: 200,
                        width: double.infinity,
                        fit: BoxFit.cover,
                      ),
                    ),
                    Positioned(
                      top: 8,
                      right: 8,
                      child: GestureDetector(
                        onTap: () {
                          setState(() {
                            selectedImageBase64 = null;
                          });
                        },
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: Colors.black54,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: const Icon(
                            Icons.close,
                            color: Colors.white,
                            size: 18,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              if (selectedImageBase64 != null) const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        await pickImage();
                        setState(() {}); // update preview in modal
                      },
                      icon: const Icon(Icons.image_outlined, size: 20),
                      label: const Text("Add Photo"),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF6366F1),
                        side: const BorderSide(color: Color(0xFFE5E7EB)),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () {
                        if (contentCtrl.text.trim().isNotEmpty) {
                          createPost(contentCtrl.text);
                          Navigator.pop(context);
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF6366F1),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text(
                        "Post",
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  void showReplyDialog(String postId, {String? parentReplyId}) {
    TextEditingController replyCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (_) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                "Write a Reply",
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF1F2937),
                ),
              ),
              const SizedBox(height: 16),
              Container(
                decoration: BoxDecoration(
                  color: const Color(0xFFF9FAFB),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE5E7EB)),
                ),
                child: TextField(
                  controller: replyCtrl,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    hintText: "Share your thoughts...",
                    hintStyle: TextStyle(color: Color(0xFF9CA3AF)),
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.all(12),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    child: const Text(
                      "Cancel",
                      style: TextStyle(color: Color(0xFF6B7280)),
                    ),
                    onPressed: () => Navigator.pop(context),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF6366F1),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 12,
                      ),
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: const Text(
                      "Reply",
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    onPressed: () {
                      if (replyCtrl.text.trim().isNotEmpty) {
                        addReply(postId, replyCtrl.text, parentReplyId: parentReplyId);
                        Navigator.pop(context);
                      }
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // NEW: build avatar using cached local avatar if available
  Widget _avatarFor(String name, String? email, {double radius = 22}) {
    if (email != null && _localAvatars.containsKey(email)) {
      try {
        final base64 = _localAvatars[email]!;
        final bytes = base64Decode(base64);
        return CircleAvatar(
          radius: radius,
          backgroundColor: Colors.transparent,
          backgroundImage: MemoryImage(bytes),
        );
      } catch (e) {
        // fallback to initial avatar if decode fails
      }
    }
    // fallback: gradient initial avatar (same style you had)
    return Container(
      width: radius * 2,
      height: radius * 2,
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFFDDD6FE), Color(0xFFB9A7FF)]),
        shape: BoxShape.circle,
      ),
      child: Center(
        child: Text(
          (name.isNotEmpty ? name[0].toUpperCase() : '?'),
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: radius * 0.9,
            color: const Color(0xFF4C33FF),
          ),
        ),
      ),
    );
  }

  Widget buildReplies(String postId, List replies, {String? parentId}) {
    return Column(
      children: replies.map((r) {
        bool replyOwner = r["email"] == widget.userEmail;
        List nestedReplies = r["replies"] ?? [];

        return Container(
          margin: EdgeInsets.only(left: parentId == null ? 0 : 20, top: 8),
          decoration: BoxDecoration(
            color: const Color(0xFFF9FAFB),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE5E7EB), width: 1),
          ),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    // use email to show local avatar if exists
                    _avatarFor(r["author"], r["email"], radius: 14),
                    const SizedBox(width: 8),
                    Expanded(
                      // <-- make the reply author's name tappable to open public profile
                      child: InkWell(
                        onTap: () {
                          final authorEmail = r["email"] ?? "";
                          if (authorEmail.isNotEmpty) {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => PublicProfilePage(
                                  name: r["author"] ?? "Unknown",
                                  email: authorEmail,
                                ),
                              ),
                            );
                          }
                        },
                        child: Text(
                          r["author"],
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                            color: Color(0xFF1F2937),
                          ),
                        ),
                      ),
                    ),
                    if (replyOwner)
                      IconButton(
                        icon: const Icon(Icons.delete_outline, size: 18, color: Color(0xFFEF4444)),
                        constraints: const BoxConstraints(),
                        padding: EdgeInsets.zero,
                        onPressed: () => deleteReply(postId, r["_id"]),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  r["content"],
                  style: const TextStyle(
                    fontSize: 14,
                    color: Color(0xFF374151),
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 4),
                TextButton.icon(
                  onPressed: () => showReplyDialog(postId, parentReplyId: r["_id"]),
                  icon: const Icon(Icons.reply, size: 16),
                  label: const Text("Reply"),
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFF6366F1),
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(0, 30),
                  ),
                ),
                if (nestedReplies.isNotEmpty) buildReplies(postId, nestedReplies, parentId: r["_id"]),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9FAFB),
      appBar: AppBar(
        title: const Text(
          "Community",
          style: TextStyle(
            color: Color(0xFF1F2937),
            fontWeight: FontWeight.w700,
            fontSize: 22,
            letterSpacing: -0.5,
          ),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: false,
        iconTheme: const IconThemeData(color: Color(0xFF1F2937)),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(
            color: const Color(0xFFE5E7EB),
            height: 1,
          ),
        ),
      ),
      floatingActionButton: Container(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF6366F1), Color(0xFF8B5CF6)],
          ),
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF6366F1).withOpacity(0.3),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: FloatingActionButton.extended(
          onPressed: showNewPostDialog,
          backgroundColor: Colors.transparent,
          elevation: 0,
          icon: const Icon(Icons.edit_rounded, size: 22),
          label: const Text(
            "New Post",
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
          ),
        ),
      ),
      body: posts.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF3F4F6),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.forum_outlined,
                      size: 64,
                      color: Color(0xFF9CA3AF),
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    "No Posts Yet",
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF1F2937),
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    "Be the first to share something!",
                    style: TextStyle(
                      fontSize: 14,
                      color: Color(0xFF6B7280),
                    ),
                  ),
                ],
              ),
            )
          : RefreshIndicator(
              onRefresh: fetchPosts,
              color: const Color(0xFF6366F1),
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(vertical: 16),
                itemCount: posts.length,
                itemBuilder: (context, index) {
                  var post = posts[index];
                  bool isOwner = post["email"] == widget.userEmail;
                  List replies = post["replies"] ?? [];
                  bool alreadyLiked = (post["likes"] as List).contains(widget.userEmail);
                  int likesCount = (post["likes"] ?? []).length;

                  return Container(
                    margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.04),
                          blurRadius: 10,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              // USE LOCAL avatar if found for post author
                              _avatarFor(post["author"], post["email"], radius: 22),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    // <-- tappable author name: navigates to PublicProfilePage
                                    InkWell(
                                      onTap: () {
                                        final authorEmail = post["email"] ?? "";
                                        if (authorEmail.isNotEmpty) {
                                          Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (_) => PublicProfilePage(
                                                name: post["author"] ?? "Unknown",
                                                email: authorEmail,
                                              ),
                                            ),
                                          );
                                        }
                                      },
                                      child: Text(
                                        post["author"],
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 16,
                                          color: Color(0xFF1F2937),
                                        ),
                                      ),
                                    ),
                                    const Text(
                                      "Student",
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: Color(0xFF9CA3AF),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (isOwner)
                                IconButton(
                                  icon: const Icon(
                                    Icons.delete_outline_rounded,
                                    color: Color(0xFFEF4444),
                                    size: 22,
                                  ),
                                  onPressed: () => deletePost(post["_id"]),
                                ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Text(
                            post["content"],
                            style: const TextStyle(
                              fontSize: 15,
                              height: 1.5,
                              color: Color(0xFF374151),
                            ),
                          ),
                          if (post["image"] != null) ...[
                            const SizedBox(height: 14),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(16),
                              child: Image.memory(
                                base64Decode(post["image"]),
                                width: double.infinity,
                                fit: BoxFit.cover,
                              ),
                            ),
                          ],
                          const SizedBox(height: 12),
                          Container(height: 1, color: const Color(0xFFE5E7EB)),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: InkWell(
                                  onTap: () => toggleLike(post["_id"], alreadyLiked),
                                  borderRadius: BorderRadius.circular(10),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(vertical: 8),
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          alreadyLiked ? Icons.favorite_rounded : Icons.favorite_outline_rounded,
                                          color: alreadyLiked ? const Color(0xFFEF4444) : const Color(0xFF6B7280),
                                          size: 22,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          likesCount > 0 ? "$likesCount" : "Like",
                                          style: TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w600,
                                            color: alreadyLiked ? const Color(0xFFEF4444) : const Color(0xFF6B7280),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              Container(width: 1, height: 24, color: const Color(0xFFE5E7EB)),
                              Expanded(
                                child: InkWell(
                                  onTap: () => showReplyDialog(post["_id"]),
                                  borderRadius: BorderRadius.circular(10),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(vertical: 8),
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        const Icon(Icons.chat_bubble_outline_rounded, color: Color(0xFF6B7280), size: 22),
                                        const SizedBox(width: 6),
                                        Text(
                                          replies.isNotEmpty ? "${replies.length}" : "Reply",
                                          style: const TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w600,
                                            color: Color(0xFF6B7280),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (replies.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            buildReplies(post["_id"], replies),
                          ],
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
    );
  }
}