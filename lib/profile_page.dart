import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:image_picker/image_picker.dart'; // NEW
import 'login_page.dart'; // import your login page
import 'config.dart';

class ProfilePage extends StatefulWidget {
  final String name, email, course, section;

  ProfilePage({
    required this.name,
    required this.email,
    required this.course,
    required this.section,
  });

  @override
  _ProfilePageState createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  // ✅ Secure storage instance
  final storage = const FlutterSecureStorage();

  // NEW: image picker & local storage fields
  final ImagePicker _picker = ImagePicker();
  File? _localImageFile; // temporary local file chosen
  String? _base64FromStorage; // persisted base64 image (if any)

  int currentStep = 0;
  TextEditingController emailController = TextEditingController();
  TextEditingController otpController = TextEditingController();
  TextEditingController newPassController = TextEditingController();
  TextEditingController confirmPassController = TextEditingController();

  // ✅ Use AppConfig instead of hardcoding
  final String baseUrl = AppConfig.baseUrl;

  @override
  void initState() {
    super.initState();
    emailController.text = widget.email;
    _loadSavedProfileImage(); // NEW: load persisted avatar if exists
  }

  // NEW: load saved base64 image from secure storage if present
  Future<void> _loadSavedProfileImage() async {
    try {
      final saved = await storage.read(key: 'profile_image_base64_${widget.email}');
      if (saved != null && saved.isNotEmpty) {
        setState(() => _base64FromStorage = saved);
      }
    } catch (e) {
      // ignore load errors
      print("Error loading saved profile image: $e");
    }
  }

  // ✅ Clear stored user data on logout
  Future<void> _clearUserData() async {
    await storage.delete(key: 'user_data');
    // optionally keep or remove profile image — we won't remove it automatically
    // await storage.delete(key: 'profile_image_base64_${widget.email}');
  }

  void previousStep() {
    if (currentStep > 0) {
      setState(() {
        currentStep--;
      });
    }
  }

  Future<bool> verifyOtp() async {
    final res = await http.post(
      Uri.parse("$baseUrl/verify-otp"),
      headers: {"Content-Type": "application/json"},
      body: jsonEncode({
        "email": emailController.text,
        "otp": otpController.text,
      }),
    );

    final data = jsonDecode(res.body);
    if (!mounted) return false;
    if (data["status"] == "success") {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("OTP verified successfully"), backgroundColor: Colors.green),
      );
      return true;
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Invalid OTP"), backgroundColor: Colors.red),
      );
      return false;
    }
  }

  Future<void> changePassword(BuildContext context) async {
    final newPass = newPassController.text.trim();
    final confirmPass = confirmPassController.text.trim();

    if (newPass.isEmpty || confirmPass.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Please enter both fields"), backgroundColor: Colors.red),
      );
      return;
    }

    if (newPass != confirmPass) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Passwords do not match"), backgroundColor: Colors.red),
      );
      return;
    }

    // Call backend
    final res = await http.post(
      Uri.parse("$baseUrl/change_password"),
      headers: {"Content-Type": "application/json"},
      body: jsonEncode({
        "email": emailController.text,
        "otp": otpController.text, // send OTP to verify identity
        "new_password": newPass,
      }),
    );

    if (!mounted) return;
    final data = jsonDecode(res.body);
    if (data["status"] == "success") {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Password Changed Successfully"), backgroundColor: Colors.green),
      );
      if (Navigator.canPop(context)) Navigator.pop(context);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error: ${data['message']}"), backgroundColor: Colors.red),
      );
    }
  }

  // ========== NEW: Image pick + upload logic ==========
  /// Pick image from gallery, save locally (secure storage) and upload to server.
  Future<void> _pickImageAndUpload() async {
    try {
      final XFile? picked = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1200,
        maxHeight: 1200,
        imageQuality: 85, // compress a bit
      );
      if (picked == null) return;

      final file = File(picked.path);
      setState(() {
        _localImageFile = file;
      });

      final bytes = await file.readAsBytes();
      final base64Str = base64Encode(bytes);

      // Save locally in secure storage so avatar persists
      await storage.write(key: 'profile_image_base64_${widget.email}', value: base64Str);
      setState(() => _base64FromStorage = base64Str);

      // Upload to server as base64 JSON (your backend must accept this)
      _uploadImageAsBase64(base64Str);

      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Profile picture updated")));
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Failed to pick/upload image: $e")));
    }
  }

  /// Upload base64 image as JSON. Change endpoint if your server expects multipart.
  Future<void> _uploadImageAsBase64(String base64Str) async {
    try {
      final res = await http.post(
        Uri.parse("$baseUrl/profile/upload_base64"), // adapt to your backend route
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({
          "email": widget.email,
          "image_base64": base64Str,
        }),
      );
      if (res.statusCode == 200) {
        // accepted
      } else {
        print("Profile upload returned ${res.statusCode}: ${res.body}");
      }
    } catch (e) {
      print("Error uploading profile image: $e");
    }
  }
  // ========== END image logic ==========

  /// Build avatar widget (prefers _localImageFile -> _base64FromStorage -> fallback initial)
  Widget _buildAvatar() {
    Widget avatarChild;

    if (_localImageFile != null) {
      avatarChild = ClipOval(
        child: Image.file(_localImageFile!, width: 120, height: 120, fit: BoxFit.cover),
      );
    } else if (_base64FromStorage != null && _base64FromStorage!.isNotEmpty) {
      try {
        final Uint8List bytes = base64Decode(_base64FromStorage!);
        avatarChild = ClipOval(
          child: Image.memory(bytes, width: 120, height: 120, fit: BoxFit.cover),
        );
      } catch (e) {
        avatarChild = _initialCircle();
      }
    } else {
      avatarChild = _initialCircle();
    }

    // Stack to place pencil button (like WhatsApp)
    return Stack(
      alignment: Alignment.center,
      children: [
        Container(
          width: 120,
          height: 120,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 6, offset: Offset(0, 3))],
          ),
          child: avatarChild,
        ),
        Positioned(
          right: 0,
          bottom: 0,
          child: GestureDetector(
            onTap: _pickImageAndUpload,
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.grey.shade200),
              ),
              padding: EdgeInsets.all(6),
              child: Icon(Icons.edit, size: 18, color: Colors.blueAccent),
            ),
          ),
        ),
      ],
    );
  }

  // fallback circle with initial letter
  Widget _initialCircle() {
    final initial = widget.name.isNotEmpty ? widget.name[0].toUpperCase() : '?';
    return CircleAvatar(
      radius: 60,
      backgroundColor: Colors.blueAccent,
      child: Text(initial, style: TextStyle(fontSize: 48, color: Colors.white)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text("Profile"),
        centerTitle: true,
        backgroundColor: Colors.blueAccent,
        actions: [
          IconButton(
            icon: Icon(Icons.logout),
            tooltip: "Logout",
            onPressed: () async {
              final confirm = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: Text("Confirm Logout"),
                  content: Text("Are you sure you want to logout?"),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.of(ctx).pop(false),
                      child: Text("Cancel"),
                    ),
                    ElevatedButton(
                      onPressed: () => Navigator.of(ctx).pop(true),
                      child: Text("Logout"),
                    ),
                  ],
                ),
              );

              if (confirm == true) {
                // ✅ Clear secure storage on logout
                await _clearUserData();

                if (!mounted) return;
                Navigator.pushAndRemoveUntil(
                  context,
                  MaterialPageRoute(builder: (_) => LoginPage()),
                  (route) => false,
                );
              }
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Card(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
              elevation: 5,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    // <<-- REPLACED: show editable avatar here
                    _buildAvatar(),
                    SizedBox(height: 15),
                    Text(widget.name, style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                    SizedBox(height: 5),
                    Text(widget.email, style: TextStyle(color: Colors.grey[600])),
                    Divider(height: 30, thickness: 1),
                    ListTile(
                      leading: Icon(Icons.school, color: Colors.blueAccent),
                      title: Text("Course"),
                      subtitle: Text(widget.course),
                    ),
                    ListTile(
                      leading: Icon(Icons.class_, color: Colors.blueAccent),
                      title: Text("Section"),
                      subtitle: Text(widget.section),
                    ),
                    SizedBox(height: 10),
                    ElevatedButton.icon(
                      onPressed: () {
                        showModalBottomSheet(
                          context: context,
                          isScrollControlled: true,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
                          ),
                          builder: (_) => changePasswordSheet(),
                        );
                      },
                      icon: Icon(Icons.lock),
                      label: Text("Change Password"),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.blueAccent,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        padding: EdgeInsets.symmetric(vertical: 12, horizontal: 20),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget changePasswordSheet() {
    return StatefulBuilder(
      builder: (context, setModalState) {
        bool isSendingOtp = false;
        bool isVerifyingOtp = false;
        bool otpVerified = false;
        bool isChangingPassword = false;

        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom,
            left: 20,
            right: 20,
            top: 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text("Change Password",
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              SizedBox(height: 20),
              Stepper(
                currentStep: currentStep,
                onStepContinue: () async {
                  if (currentStep == 0) {
                    if (isSendingOtp) return;
                    setModalState(() => isSendingOtp = true);

                    // Send OTP
                    final res = await http.post(
                      Uri.parse("$baseUrl/send-otp"),
                      headers: {"Content-Type": "application/json"},
                      body: jsonEncode({"email": emailController.text}),
                    );
                    final data = jsonDecode(res.body);

                    if (data["status"]?.toLowerCase() == "success") {
                      ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text("OTP sent to your email")));
                      setModalState(() => currentStep = 1);
                    } else {
                      ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text("Error: ${data['message']}")));
                    }

                    setModalState(() => isSendingOtp = false);
                  } else if (currentStep == 1) {
                    if (isVerifyingOtp) return;
                    setModalState(() => isVerifyingOtp = true);

                    final res = await http.post(
                      Uri.parse("$baseUrl/verify-otp"),
                      headers: {"Content-Type": "application/json"},
                      body: jsonEncode({
                        "email": emailController.text,
                        "otp": otpController.text,
                      }),
                    );
                    final data = jsonDecode(res.body);

                    if (data["status"]?.toLowerCase() == "success") {
                      setModalState(() {
                        otpVerified = true;
                        currentStep = 2;
                      });
                      ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text("OTP verified")));
                    } else {
                      ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text("Invalid OTP")));
                    }

                    setModalState(() => isVerifyingOtp = false);
                  } else if (currentStep == 2) {
                    if (isChangingPassword) return;
                    final newPass = newPassController.text.trim();
                    final confirmPass = confirmPassController.text.trim();

                    if (newPass.isEmpty || newPass != confirmPass) {
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                          content: Text("Passwords do not match or empty")));
                      return;
                    }

                    setModalState(() => isChangingPassword = true);

                    // Call reset-password endpoint
                    final res = await http.post(
                      Uri.parse("$baseUrl/reset-password"),
                      headers: {"Content-Type": "application/json"},
                      body: jsonEncode({
                        "email": emailController.text,
                        "new_password": newPass,
                      }),
                    );
                    final data = jsonDecode(res.body);

                    if (data["status"]?.toLowerCase() == "success") {
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                        content: Text("Password changed successfully"),
                        backgroundColor: Colors.green,
                      ));
                      Navigator.pop(context); // auto close modal
                    } else {
                      ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text("Error: ${data['message']}")));
                    }

                    setModalState(() => isChangingPassword = false);
                  }
                },
                onStepCancel: () {
                  if (currentStep > 0) setModalState(() => currentStep--);
                },
                controlsBuilder: (context, details) {
                  return Row(
                    children: [
                      ElevatedButton(
                        onPressed: details.onStepContinue,
                        child: currentStep == 0 && isSendingOtp
                            ? Row(
                                children: [
                                  SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  ),
                                  SizedBox(width: 10),
                                  Text("Sending..."),
                                ],
                              )
                            : currentStep == 1 && isVerifyingOtp
                                ? Row(
                                    children: [
                                      SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      ),
                                      SizedBox(width: 10),
                                      Text("Verifying..."),
                                    ],
                                  )
                                : currentStep == 2 && isChangingPassword
                                    ? Row(
                                        children: [
                                          SizedBox(
                                            width: 16,
                                            height: 16,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: Colors.white,
                                            ),
                                          ),
                                          SizedBox(width: 10),
                                          Text("Changing..."),
                                        ],
                                      )
                                    : Text(currentStep == 2 ? "Change" : "Continue"),
                      ),
                      SizedBox(width: 10),
                      if (currentStep > 0)
                        ElevatedButton(
                          onPressed: details.onStepCancel,
                          child: Text("Back"),
                        ),
                      if (otpVerified && currentStep == 1)
                        Padding(
                          padding: const EdgeInsets.only(left: 10),
                          child: Icon(Icons.check_circle,
                              color: Colors.green, size: 28),
                        ),
                    ],
                  );
                },
                steps: [
                  Step(
                    title: Text("Enter Email"),
                    content: TextField(
                      controller: emailController,
                      enabled: false,
                      decoration: InputDecoration(
                          labelText: "Email", border: OutlineInputBorder()),
                    ),
                    isActive: currentStep == 0,
                  ),
                  Step(
                    title: Text("Verify OTP"),
                    content: TextField(
                      controller: otpController,
                      decoration: InputDecoration(
                          labelText: "Enter OTP", border: OutlineInputBorder()),
                    ),
                    isActive: currentStep == 1,
                  ),
                  Step(
                    title: Text("New Password"),
                    content: Column(
                      children: [
                        TextField(
                          controller: newPassController,
                          obscureText: true,
                          decoration: InputDecoration(
                              labelText: "New Password",
                              border: OutlineInputBorder()),
                        ),
                        SizedBox(height: 10),
                        TextField(
                          controller: confirmPassController,
                          obscureText: true,
                          decoration: InputDecoration(
                              labelText: "Confirm Password",
                              border: OutlineInputBorder()),
                        ),
                      ],
                    ),
                    isActive: currentStep == 2,
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}