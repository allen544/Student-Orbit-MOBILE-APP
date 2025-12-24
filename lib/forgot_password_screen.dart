import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'config.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final PageController _pageController = PageController();
  int _currentStep = 0;

  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _otpController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmPasswordController = TextEditingController();

  bool _isPasswordObscured = true;
  bool _isConfirmPasswordObscured = true;
  bool _loading = false;

  @override
  void dispose() {
    _pageController.dispose();
    _emailController.dispose();
    _otpController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  void _goToNextPage() {
    if (_currentStep < 2) {
      setState(() {
        _currentStep++;
      });
      _pageController.animateToPage(
        _currentStep,
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeInOut,
      );
    }
  }

  void _goToPreviousPage() {
    if (_currentStep > 0) {
      setState(() {
        _currentStep--;
      });
      _pageController.animateToPage(
        _currentStep,
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeInOut,
      );
    }
  }

  Future<void> _sendOtp() async {
    setState(() => _loading = true);
    final response = await http.post(
      Uri.parse(AppConfig.endpoint("/send-otp")),
      headers: {"Content-Type": "application/json"},
      body: jsonEncode({"email": _emailController.text.trim()}),
    );
    setState(() => _loading = false);

    final data = jsonDecode(response.body);
    if (response.statusCode == 200 && data["status"] == "success") {
      _showSnack("OTP sent to your email");
      _goToNextPage();
    } else {
      _showSnack(data["message"] ?? "Failed to send OTP", error: true);
    }
  }

  Future<void> _verifyOtp() async {
    setState(() => _loading = true);
    final response = await http.post(
      Uri.parse(AppConfig.endpoint("/verify-otp")),
      headers: {"Content-Type": "application/json"},
      body: jsonEncode({
        "email": _emailController.text.trim(),
        "otp": _otpController.text.trim(),
      }),
    );
    setState(() => _loading = false);

    final data = jsonDecode(response.body);
    if (response.statusCode == 200 && data["status"] == "success") {
      _showSnack("OTP verified successfully");
      _goToNextPage();
    } else {
      _showSnack(data["message"] ?? "Invalid OTP", error: true);
    }
  }

  Future<void> _resetPassword() async {
    if (_passwordController.text != _confirmPasswordController.text) {
      _showSnack("Passwords do not match!", error: true);
      return;
    }

    setState(() => _loading = true);
    final response = await http.post(
      Uri.parse(AppConfig.endpoint("/reset-password")),
      headers: {"Content-Type": "application/json"},
      body: jsonEncode({
        "email": _emailController.text.trim(),
        "new_password": _passwordController.text.trim(),
      }),
    );
    setState(() => _loading = false);

    final data = jsonDecode(response.body);
    if (response.statusCode == 200 && data["status"] == "success") {
      _showSnack("Password reset successful!");
      Future.delayed(const Duration(seconds: 1), () => Navigator.of(context).pop());
    } else {
      _showSnack(data["message"] ?? "Failed to reset password", error: true);
    }
  }

  void _showSnack(String msg, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: error ? Colors.red : Colors.green),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.black54),
          onPressed: () {
            if (_currentStep == 0) {
              Navigator.of(context).pop();
            } else {
              _goToPreviousPage();
            }
          },
        ),
      ),
      body: Stack(
        children: [
          // Background bubbles
          Positioned(
            top: -size.height * 0.15,
            left: -size.width * 0.4,
            child: Container(
              width: size.width * 0.9,
              height: size.width * 0.9,
              decoration: BoxDecoration(
                color: Colors.blue.shade50.withOpacity(0.8),
                shape: BoxShape.circle,
              ),
            ),
          ),
          Positioned(
            bottom: -size.height * 0.2,
            right: -size.width * 0.5,
            child: Container(
              width: size.width,
              height: size.width,
              decoration: BoxDecoration(
                color: const Color(0xFFFDE2E8).withOpacity(0.5),
                shape: BoxShape.circle,
              ),
            ),
          ),

          SafeArea(
            child: Column(
              children: [
                const SizedBox(height: 20),
                _buildStepper(),
                const SizedBox(height: 50),
                Expanded(
                  child: PageView(
                    controller: _pageController,
                    physics: const NeverScrollableScrollPhysics(),
                    children: [
                      _buildStepUI(
                        title: 'Forgot Password',
                        subtitle: 'Enter your email to receive a verification code.',
                        formField: _buildTextField(
                          controller: _emailController,
                          hintText: 'Email',
                          icon: Icons.email_outlined,
                        ),
                        buttonLabel: 'Send Code',
                        onButtonPressed: _sendOtp,
                      ),
                      _buildStepUI(
                        title: 'Enter OTP',
                        subtitle: 'A 6-digit code has been sent to\n${_emailController.text}',
                        formField: _buildTextField(
                          controller: _otpController,
                          hintText: 'Verification Code',
                          icon: Icons.pin_outlined,
                          keyboardType: TextInputType.number,
                        ),
                        buttonLabel: 'Verify',
                        onButtonPressed: _verifyOtp,
                      ),
                      _buildStepUI(
                        title: 'Create New Password',
                        subtitle: 'Your new password must be different from previous ones.',
                        formField: Column(
                          children: [
                            _buildTextField(
                              controller: _passwordController,
                              hintText: 'New Password',
                              icon: Icons.lock_outline,
                              isObscure: _isPasswordObscured,
                              suffixIcon: IconButton(
                                icon: Icon(_isPasswordObscured ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                                onPressed: () => setState(() => _isPasswordObscured = !_isPasswordObscured),
                              ),
                            ),
                            const SizedBox(height: 20),
                            _buildTextField(
                              controller: _confirmPasswordController,
                              hintText: 'Confirm Password',
                              icon: Icons.lock_outline,
                              isObscure: _isConfirmPasswordObscured,
                              suffixIcon: IconButton(
                                icon: Icon(_isConfirmPasswordObscured ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                                onPressed: () => setState(() => _isConfirmPasswordObscured = !_isConfirmPasswordObscured),
                              ),
                            ),
                          ],
                        ),
                        buttonLabel: 'Reset Password',
                        onButtonPressed: _resetPassword,
                      ),
                    ],
                  ),
                ),
                if (_loading) const Padding(
                  padding: EdgeInsets.all(16.0),
                  child: CircularProgressIndicator(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // --- UI helper widgets ---
  Widget _buildStepper() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 40),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _buildStepCircle(step: 0, label: 'Email'),
          _buildStepConnector(step: 0),
          _buildStepCircle(step: 1, label: 'Verify'),
          _buildStepConnector(step: 1),
          _buildStepCircle(step: 2, label: 'Password'),
        ],
      ),
    );
  }

  Widget _buildStepCircle({required int step, required String label}) {
    bool isActive = _currentStep == step;
    Color activeColor = const Color(0xFF6A7BFE);
    Color inactiveColor = Colors.grey.shade300;

    return Column(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: isActive ? activeColor : Colors.white,
            shape: BoxShape.circle,
            border: Border.all(
              color: isActive ? activeColor : inactiveColor,
              width: 2,
            ),
          ),
          child: Center(
            child: Text(
              '${step + 1}',
              style: TextStyle(
                color: isActive ? Colors.white : inactiveColor,
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          label,
          style: TextStyle(
            color: isActive ? Colors.black87 : Colors.grey.shade400,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildStepConnector({required int step}) {
    bool isCompleted = _currentStep > step;
    Color activeColor = const Color(0xFF6A7BFE);
    Color inactiveColor = Colors.grey.shade300;

    return Expanded(
      child: Container(
        height: 2,
        color: isCompleted ? activeColor : inactiveColor,
        margin: const EdgeInsets.fromLTRB(8, 0, 8, 28),
      ),
    );
  }

  Widget _buildStepUI({
    required String title,
    required String subtitle,
    required Widget formField,
    required String buttonLabel,
    required VoidCallback onButtonPressed,
  }) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold, color: Colors.black87),
          ),
          const SizedBox(height: 16),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 16, color: Colors.grey.shade600, height: 1.5),
          ),
          const SizedBox(height: 40),
          formField,
          const SizedBox(height: 40),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: onButtonPressed,
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 18),
                backgroundColor: const Color(0xFF6A7BFE),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                elevation: 5,
                shadowColor: const Color(0xFF6A7BFE).withOpacity(0.4),
              ),
              child: Text(
                buttonLabel,
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String hintText,
    required IconData icon,
    bool isObscure = false,
    Widget? suffixIcon,
    TextInputType? keyboardType,
  }) {
    return TextFormField(
      controller: controller,
      obscureText: isObscure,
      keyboardType: keyboardType,
      decoration: InputDecoration(
        hintText: hintText,
        prefixIcon: Icon(icon, color: Colors.grey.shade500),
        suffixIcon: suffixIcon,
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(vertical: 20, horizontal: 25),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: Colors.grey.shade200, width: 1.5),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: Colors.grey.shade200, width: 1.5),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: const Color(0xFF6A7BFE), width: 2),
        ),
      ),
    );
  }
}
