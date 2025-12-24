import 'package:flutter/material.dart';
import 'dart:async'; // Required for the Timer
import 'login_page.dart'; // Make sure this path is correct

class SplashScreen extends StatefulWidget {
  @override
  _SplashScreenState createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    // Use a Timer to wait for 3-4 seconds before navigating
    Timer(Duration(seconds: 4), () {
      // Navigate to the Login Page after the timer finishes
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => LoginPage()), // Your login widget
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white, // Default background, will be covered by Stack
      body: Stack(
        children: [
          // Background Design (similar to Image 2)
          Positioned(
            top: -100,
            left: -150,
            child: Container(
              width: 300,
              height: 300,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.blue.withOpacity(0.1), // Light blue circle
              ),
            ),
          ),
          Positioned(
            bottom: -100,
            right: -150,
            child: Container(
              width: 300,
              height: 300,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.blue.withOpacity(0.1), // Light blue circle
              ),
            ),
          ),
          Positioned(
            top: 50,
            right: -50,
            child: Container(
              width: 200,
              height: 200,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(50), // Rounded square
                color: Colors.blue.withOpacity(0.05), // Very light blue
              ),
            ),
          ),
          // Main content: Logo, text, and loading indicator
          Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Your Logo (Image 1)
                Image.asset(
                  'assets/student_orbit_logo.png', // <--- IMPORTANT: Update this path to your actual logo asset
                  height: 150, // Adjust height as needed
                ),
                SizedBox(height: 20),
                Text(
                  'Student Orbit',
                  style: TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.bold,
                    color: Colors.black, // Changed to black to match Image 2
                  ),
                ),
                SizedBox(height: 10),
                Text(
                  'Welcome to Student Orbit',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w600,
                    color: Colors.black54, // Changed to black54 to match Image 2
                  ),
                ),
                SizedBox(height: 5),
                Text(
                  'Your digital campus experience\nbegins here',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 16,
                    color: Colors.black54,
                  ),
                ),
                SizedBox(height: 100), // More space for the loader
                // Loading indicator at the bottom
                CircularProgressIndicator(
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.blue),
                ),
                SizedBox(height: 20),
                Text(
                  'Loading...',
                  style: TextStyle(
                    fontSize: 16,
                    color: Colors.black54,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}