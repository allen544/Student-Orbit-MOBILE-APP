import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
 import 'config.dart';  

class RegisterPage extends StatefulWidget {
  @override
  _RegisterPageState createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final _formKey = GlobalKey<FormState>(); // Added for form validation
  final nameController = TextEditingController();
  final emailController = TextEditingController();
  final courseController = TextEditingController();
  final sectionController = TextEditingController();

  void register() async {
    // Validate the form before proceeding
    if (!_formKey.currentState!.validate()) {
      return;
    }

    // Show a loading indicator
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return Center(child: CircularProgressIndicator());
      },
    );

    try {
      var url = Uri.parse(AppConfig.endpoint("/register"));

      var response = await http.post(url,
          headers: {"Content-Type": "application/json"},
          body: jsonEncode({
            "name": nameController.text.trim(),
            "email": emailController.text.trim(),
            "course": courseController.text.trim(),
            "section": sectionController.text.trim()
          }));
      
      Navigator.of(context).pop(); // Dismiss loading dialog

      if (!mounted) return;

      var data = jsonDecode(response.body);

      if (response.statusCode == 200) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Registered successfully! Check your mail for a temporary password."),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 3),
          ),
        );
        Future.delayed(Duration(seconds: 3), () {
          if (mounted) Navigator.pop(context);
        });
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(data["message"] ?? "An error occurred during registration."),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      Navigator.of(context).pop(); // Dismiss loading dialog on error
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Cannot connect to server.")),
      );
    }
  }

  @override
  void dispose() {
    nameController.dispose();
    emailController.dispose();
    courseController.dispose();
    sectionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.of(context).size;

    return Scaffold(
      body: Stack(
        children: [
          // Background shapes (consistent with LoginPage)
          Container(
            color: Colors.white,
          ),
          Positioned(
            top: -screenSize.width * 0.3,
            left: -screenSize.width * 0.4,
            child: Container(
              width: screenSize.width,
              height: screenSize.width,
              decoration: BoxDecoration(
                color: Colors.blue.shade100.withOpacity(0.5),
                shape: BoxShape.circle,
              ),
            ),
          ),
          Positioned(
            bottom: -screenSize.width * 0.5,
            right: -screenSize.width * 0.6,
            child: Container(
              width: screenSize.width * 1.2,
              height: screenSize.width * 1.2,
              decoration: BoxDecoration(
                color: Color(0xFFE0C3FC).withOpacity(0.4),
                shape: BoxShape.circle,
              ),
            ),
          ),

          // Registration Form UI
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24.0),
                child: Form( // Wrap in a Form widget for validation
                  key: _formKey,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        "Create Account",
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.bold,
                          color: Colors.grey.shade800,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        "Let's get you started!",
                        style: TextStyle(
                          fontSize: 16,
                          color: Colors.grey.shade600,
                        ),
                      ),
                      const SizedBox(height: 30),
                      Card(
                        elevation: 4,
                        shadowColor: Colors.black.withOpacity(0.1),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(24.0),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              // Name TextFormField
                              TextFormField(
                                controller: nameController,
                                decoration: _buildInputDecoration(hintText: "Full Name", icon: Icons.person_outline),
                                validator: (value) => value!.isEmpty ? 'Please enter your name' : null,
                              ),
                              const SizedBox(height: 20),
                              // Email TextFormField
                              TextFormField(
                                controller: emailController,
                                decoration: _buildInputDecoration(hintText: "Email", icon: Icons.email_outlined),
                                keyboardType: TextInputType.emailAddress,
                                validator: (value) {
                                  if (value!.isEmpty) return 'Please enter an email';
                                  if (!value.contains('@')) return 'Please enter a valid email';
                                  return null;
                                },
                              ),
                              const SizedBox(height: 20),
                              // Course TextFormField
                              TextFormField(
                                controller: courseController,
                                decoration: _buildInputDecoration(hintText: "Course (e.g., B.Tech)", icon: Icons.school_outlined),
                                validator: (value) => value!.isEmpty ? 'Please enter your course' : null,
                              ),
                              const SizedBox(height: 20),
                              // Section TextFormField
                              TextFormField(
                                controller: sectionController,
                                decoration: _buildInputDecoration(hintText: "Section (e.g., A)", icon: Icons.group_outlined),
                                validator: (value) => value!.isEmpty ? 'Please enter your section' : null,
                              ),
                              const SizedBox(height: 30),
                              SizedBox(
                                width: double.infinity,
                                child: ElevatedButton(
                                  onPressed: register,
                                  style: ElevatedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(vertical: 16),
                                    backgroundColor: Color(0xFF5A7BFF),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  child: const Text(
                                    "REGISTER",
                                    style: TextStyle(fontSize: 16, color: Colors.white, fontWeight: FontWeight.bold),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      // "Already have an account?" Row
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text("Already have an account?", style: TextStyle(color: Colors.grey.shade600)),
                          TextButton(
                            onPressed: () {
                              Navigator.pop(context); // Go back to the previous screen (LoginPage)
                            },
                            child: Text(
                              "Login",
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF5A7BFF),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Helper method to avoid repeating decoration code
  InputDecoration _buildInputDecoration({required String hintText, required IconData icon}) {
    return InputDecoration(
      hintText: hintText,
      prefixIcon: Icon(icon, color: Colors.grey.shade600),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide.none,
      ),
      filled: true,
      fillColor: Colors.grey.shade100,
    );
  }
}