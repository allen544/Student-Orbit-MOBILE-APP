// public_profile_page.dart
import 'dart:convert';


import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'config.dart';
import 'chat_page.dart'; // <<-- make sure this exists (chat_page.dart from previous step)

class PublicProfilePage extends StatefulWidget {
  final String name;
  final String email;

  const PublicProfilePage({
    Key? key,
    required this.name,
    required this.email,
  }) : super(key: key);

  @override
  _PublicProfilePageState createState() => _PublicProfilePageState();
}

class _PublicProfilePageState extends State<PublicProfilePage> {
  final _storage = const FlutterSecureStorage();
  String? _base64Avatar;

  // Loading state - keeps UI consistent until both local + remote checks complete
  bool _loading = true;

  // optional fields (may remain null if backend not present)
  String? _course;
  String? _section;

  // display name (prefers locally stored name if present)
  late String displayName;

  // CURRENT (logged-in) user info read from secure storage (used for Message)
  String? _currentName;
  String? _currentEmail;

  @override
  void initState() {
    super.initState();
    displayName = widget.name;
    _initProfile();
  }

  /// Initialize: load local avatar & local name from secure storage,
  /// load current logged-in user info, then try fetch extra fields from backend.
  Future<void> _initProfile() async {
    try {
      await _loadLocalProfile();
      await _loadCurrentUserFromStorage();
      await _tryFetchExtraProfile(); // will quietly fail if endpoint absent
    } catch (e) {
      // ignore general init errors — we still want to show available info
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Load local avatar and optionally local name from secure storage.
  Future<void> _loadLocalProfile() async {
    try {
      final avatarKey = 'profile_image_base64_${widget.email}';
      final savedAvatar = await _storage.read(key: avatarKey);
      if (savedAvatar != null && savedAvatar.isNotEmpty) {
        _base64Avatar = savedAvatar;
      }

      // If you store user name keyed by email, try that too (optional)
      final nameKey = 'user_name_${widget.email}';
      final savedName = await _storage.read(key: nameKey);
      if (savedName != null && savedName.isNotEmpty) {
        displayName = savedName;
      }
    } catch (e) {
      // ignore local-read errors
    }
  }

  /// Try to read the currently-logged-in user from secure storage.
  /// This supports a few common storage formats:
  ///  - "user_data" -> JSON { name, email, ... }
  ///  - "user_name_<email>" + "user_email" style keys (fallback)
  Future<void> _loadCurrentUserFromStorage() async {
    try {
      // Primary: 'user_data' JSON (some of your other pages used this key)
      final raw = await _storage.read(key: 'user_data');
      if (raw != null && raw.isNotEmpty) {
        try {
          // If stored as JSON string
          final Map parsed = jsonDecode(raw);
           {
            _currentName = parsed['name']?.toString() ?? parsed['username']?.toString();
            _currentEmail = parsed['email']?.toString();
          }
        } catch (_) {
          // not JSON — perhaps stored as plain email in this key; treat as fallback later
        }
      }

      // fallback: direct keys
      if ((_currentEmail == null || _currentEmail!.isEmpty)) {
        // try common key
        final directEmail = await _storage.read(key: 'user_email');
        if (directEmail != null && directEmail.isNotEmpty) {
          _currentEmail = directEmail;
        }
      }
      if ((_currentName == null || _currentName!.isEmpty) && _currentEmail != null) {
        // try user_name_<email>
        final nameKey = 'user_name_${_currentEmail}';
        final savedName = await _storage.read(key: nameKey);
        if (savedName != null && savedName.isNotEmpty) {
          _currentName = savedName;
        }
      }

      // Very last fallback: if user_data wasn't JSON but plain "name|email" you might parse it here
      // (left out by default to avoid incorrect parsing).
    } catch (e) {
      // ignore storage read error
    }
  }

  /// Optional: fetch course & section from the backend for the given email.
  ///
  /// IMPORTANT: adapt the endpoint path to match your backend.
  Future<void> _tryFetchExtraProfile() async {
    try {
      // Try primary endpoint (adjust if your backend differs)
      final endpoints = [
        "/users/by-email?email=${Uri.encodeComponent(widget.email)}",
        "/user/profile?email=${Uri.encodeComponent(widget.email)}",
        "/users?email=${Uri.encodeComponent(widget.email)}"
      ];

      for (final p in endpoints) {
        final uri = Uri.parse(AppConfig.endpoint(p));
        try {
          final res = await http.get(uri);
          if (res.statusCode == 200) {
            final Map<String, dynamic> data = jsonDecode(res.body);

            // tolerate a few response shapes:
            // 1) { "user": { "course":"MCA", "section":"B" } }
            // 2) { "course":"MCA", "section":"B" }
            // 3) { "status":"success", "user": { ... } }
            dynamic user = data['user'] ?? data;
            if (user is Map<String, dynamic>) {
              final c = user['course'] ?? user['Course'] ?? user['courseName'];
              final s = user['section'] ?? user['Section'];
              if (c != null || s != null) {
                if (mounted) {
                  setState(() {
                    if (c != null) _course = c.toString();
                    if (s != null) _section = s.toString();
                    // Optionally override display name if backend provides one:
                    if (user['name'] != null && user['name'].toString().isNotEmpty) {
                      displayName = user['name'].toString();
                    }
                  });
                }
                return; // we found useful info, stop trying endpoints
              }
            }
          }
        } catch (e) {
          // try next endpoint on error
          continue;
        }
      }
      // If none returned course/section, we leave them null (limited profile)
    } catch (e) {
      // network or parse error — ignore to keep limited profile behavior
    }
  }

  Widget _buildAvatar(double radius) {
    if (_base64Avatar != null) {
      try {
        final bytes = base64Decode(_base64Avatar!);
        return CircleAvatar(
          radius: radius,
          backgroundImage: MemoryImage(bytes),
          backgroundColor: Colors.transparent,
        );
      } catch (e) {
        // fallback to initial if decode fails
      }
    }

    // fallback: letter avatar with gradient
    return Container(
      width: radius * 2,
      height: radius * 2,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(colors: [Color(0xFF6D8BFF), Color(0xFF9AA7FF)]),
      ),
      child: Center(
        child: Text(
          displayName.isNotEmpty ? displayName[0].toUpperCase() : '?',
          style:
              TextStyle(color: Colors.white, fontSize: radius * 0.9, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }

  void _onMessagePressed() {
    // If we don't know who the current user is, tell them to log in.
    if (_currentEmail == null || _currentEmail!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please login to message users")),
      );
      return;
    }

    // Prevent messaging yourself
    if (_currentEmail == widget.email) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("This is your profile")),
      );
      return;
    }

    // Navigate to ChatPage — chat page expects myName/myEmail and peerName/peerEmail
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChatPage(
          myName: _currentName ?? "You",
          myEmail: _currentEmail!,
          peerName: displayName,
          peerEmail: widget.email,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final radius = 56.0;

    return Scaffold(
      appBar: AppBar(
        title: Text(displayName.isNotEmpty ? displayName : "Profile"),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
        elevation: 0,
      ),
      backgroundColor: const Color(0xFFF9FAFB),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 24),
              child: Column(
                children: [
                  Card(
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    elevation: 6,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 24.0, horizontal: 18.0),
                      child: Column(
                        children: [
                          _buildAvatar(radius),
                          const SizedBox(height: 16),
                          Text(displayName, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 6),
                          Text(widget.email, style: TextStyle(color: Colors.grey[700])),
                          const SizedBox(height: 16),
                          const Divider(color: Color(0xFFECECF0)),
                          const SizedBox(height: 10),

                          // show course/section if available, otherwise hide these rows
                          if (_course != null)
                            ListTile(
                              leading: const Icon(Icons.school, color: Color(0xFF6D8BFF)),
                              title: const Text("Course"),
                              subtitle: Text(_course!),
                            ),
                          if (_section != null)
                            ListTile(
                              leading: const Icon(Icons.class_, color: Color(0xFF6D8BFF)),
                              title: const Text("Section"),
                              subtitle: Text(_section!),
                            ),

                          // If extra fields are missing, show a subtle "Limited info" text:
                          if (_course == null && _section == null)
                            Padding(
                              padding: const EdgeInsets.only(top: 8.0),
                              child: Text(
                                "Limited profile info available (local-only profile image shown if set).",
                                style: TextStyle(color: Colors.grey[600], fontSize: 13),
                                textAlign: TextAlign.center,
                              ),
                            ),

                          const SizedBox(height: 12),
                          // Message button now attempts to open ChatPage (local-only chat)
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              ElevatedButton.icon(
                                onPressed: _onMessagePressed,
                                icon: const Icon(Icons.message_outlined),
                                label: const Text("Message"),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF6366F1),
                                  foregroundColor: Colors.white,
                                ),
                              ),
                              const SizedBox(width: 12),
                              ElevatedButton.icon(
                                onPressed: null,
                                icon: const Icon(Icons.person_add_outlined),
                                label: const Text("Follow"),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.grey[100],
                                  foregroundColor: Colors.black87,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  // Optionally show posts by this user, etc.
                ],
              ),
            ),
    );
  }
}