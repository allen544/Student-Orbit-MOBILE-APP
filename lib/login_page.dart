import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'register_page.dart';
import 'student_dashboard.dart';
import 'admin_dashboard.dart';
import 'config.dart';
import 'forgot_password_screen.dart'; // 1. ADD THIS IMPORT

class LoginPage extends StatefulWidget {
  @override
  _LoginPageState createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  bool _isPasswordVisible = false;
  bool _rememberMe = true; 
  final storage = FlutterSecureStorage();

  Future<void> _saveUserData(Map<String, dynamic> studentData) async {
    String userDataString = jsonEncode(studentData);
    await storage.write(key: 'user_data', value: userDataString);
  }

  void login() async {
    // Your login logic is unchanged...
    showDialog(context: context, builder: (context) => Center(child: CircularProgressIndicator()), barrierDismissible: false);
    
    try {
      String email = emailController.text.trim();
      String password = passwordController.text.trim();

      if (email == "admin" && password == "admin123") {
         Navigator.of(context).pop();
         Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => AdminDashboard()));
         return;
      }

      var url = Uri.parse(AppConfig.endpoint("/login"));
      var response = await http.post(url,
          headers: {"Content-Type": "application/json"},
          body: jsonEncode({"email": email, "password": password}));

      Navigator.of(context).pop();

      if (!mounted) return;

      var data = jsonDecode(response.body);

      if (response.statusCode == 200 && data["status"] == "success") {
        var student = data["student"];

        if (_rememberMe) {
          await _saveUserData(student);
        }

        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => StudentDashboard(
              email: student["email"], name: student["name"],
              course: student["course"], section: student["section"],
            ),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(data["message"] ?? "Login failed.")));
      }
    } catch (e) {
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Cannot connect to server.")));
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.of(context).size;
    return Scaffold(
      body: Stack(
        children: [
          // Your existing beautiful background UI is unchanged
          Container(color: Colors.white),
          Positioned(
            top: -screenSize.width * 0.3, left: -screenSize.width * 0.4,
            child: Container(
              width: screenSize.width, height: screenSize.width,
              decoration: BoxDecoration(color: Colors.blue.shade100.withOpacity(0.5), shape: BoxShape.circle),
            ),
          ),
          Positioned(
            bottom: -screenSize.width * 0.5, right: -screenSize.width * 0.6,
            child: Container(
              width: screenSize.width * 1.2, height: screenSize.width * 1.2,
              decoration: BoxDecoration(color: Color(0xFFE0C3FC).withOpacity(0.4), shape: BoxShape.circle),
            ),
          ),
          // Your existing login form UI
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Image.asset('assets/student_orbit_logo.png', height: 100),
                    const SizedBox(height: 20),
                    Text("Welcome Back!", style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: Colors.grey.shade800)),
                    const SizedBox(height: 30),
                    Card(
                      elevation: 4, shadowColor: Colors.black.withOpacity(0.1),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                      child: Padding(
                        padding: const EdgeInsets.all(24.0),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            TextFormField(
                              controller: emailController,
                              decoration: InputDecoration(
                                hintText: "Email",
                                prefixIcon: Icon(Icons.email_outlined, color: Colors.grey.shade600),
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                                filled: true, fillColor: Colors.grey.shade100,
                              ),
                              keyboardType: TextInputType.emailAddress,
                            ),
                            const SizedBox(height: 20),
                            TextFormField(
                              controller: passwordController,
                              obscureText: !_isPasswordVisible,
                              decoration: InputDecoration(
                                hintText: "Password",
                                prefixIcon: Icon(Icons.lock_outline, color: Colors.grey.shade600),
                                suffixIcon: IconButton(
                                  icon: Icon(_isPasswordVisible ? Icons.visibility_outlined : Icons.visibility_off_outlined, color: Colors.grey.shade600),
                                  onPressed: () => setState(() => _isPasswordVisible = !_isPasswordVisible),
                                ),
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                                filled: true, fillColor: Colors.grey.shade100,
                              ),
                            ),
                            
                            // Row with Remember Me and Forgot Password
                            Padding(
                              padding: const EdgeInsets.only(top: 8.0),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Flexible(
                                    child: InkWell(
                                      onTap: () {
                                        setState(() {
                                          _rememberMe = !_rememberMe;
                                        });
                                      },
                                      borderRadius: BorderRadius.circular(4),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(vertical: 4.0),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Checkbox(
                                              value: _rememberMe,
                                              onChanged: (newValue) {
                                                setState(() {
                                                  _rememberMe = newValue!;
                                                });
                                              },
                                              activeColor: Color(0xFF5A7BFF),
                                            ),
                                            Text("Remember me", style: TextStyle(color: Colors.grey.shade700)),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                  TextButton(
                                    onPressed: () {
                                      // 2. REPLACE THE "TODO" WITH THIS NAVIGATION LOGIC
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(builder: (context) => const ForgotPasswordScreen()),
                                      );
                                    },
                                    child: Text(
                                      "Forgot?",
                                      style: TextStyle(color: Colors.blue.shade700),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 20),
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton(
                                onPressed: login,
                                style: ElevatedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(vertical: 16),
                                  backgroundColor: Color(0xFF5A7BFF),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                ),
                                child: const Text("LOG IN", style: TextStyle(fontSize: 16, color: Colors.white, fontWeight: FontWeight.bold)),
                              ),
                            ),
                            const SizedBox(height: 20),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text("Don't have an account?", style: TextStyle(color: Colors.grey.shade600)),
                                TextButton(
                                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => RegisterPage())),
                                  child: Text("Register", style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF5A7BFF))),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}