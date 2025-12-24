import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../config.dart'; // 👈 import config.dart

class StudentManagementDetail extends StatefulWidget {
  final String email; // 👈 Pass email from list page

  StudentManagementDetail({required this.email});

  @override
  _StudentManagementDetailState createState() =>
      _StudentManagementDetailState();
}

class _StudentManagementDetailState extends State<StudentManagementDetail> {
  Map<String, dynamic>? student;
  bool loading = true;

  @override
  void initState() {
    super.initState();
    fetchStudentDetails();
  }

  Future<void> fetchStudentDetails() async {
    try {
      final response = await http.get(
        Uri.parse("${AppConfig.baseUrl}/students/email/${widget.email}"), 
        // 👆 now using baseUrl from config.dart
      );

      if (response.statusCode == 200) {
        setState(() {
          student = json.decode(response.body);
          loading = false;
        });
      } else {
        setState(() {
          loading = false;
        });
        throw Exception("Failed to load student details");
      }
    } catch (e) {
      setState(() {
        loading = false;
      });
      print("Error fetching student details: $e");
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text("Student Details"),
      ),
      body: loading
          ? Center(child: CircularProgressIndicator())
          : student == null
              ? Center(child: Text("Student not found"))
              : SingleChildScrollView(
                  padding: EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      CircleAvatar(
                        radius: 50,
                        backgroundImage: student!["profilePic"] != null
                            ? NetworkImage(student!["profilePic"])
                            : null,
                        child: student!["profilePic"] == null
                            ? Text(
                                student!["name"] != null &&
                                        student!["name"].toString().isNotEmpty
                                    ? student!["name"][0]
                                    : "?",
                                style: TextStyle(fontSize: 40),
                              )
                            : null,
                      ),
                      SizedBox(height: 16),

                      Text(
                        student!["name"] ?? "Unknown",
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SizedBox(height: 10),

                      ListTile(
                        leading: Icon(Icons.email),
                        title: Text(student!["email"] ?? "N/A"),
                      ),

                      ListTile(
                        leading: Icon(Icons.school),
                        title: Text(student!["course"] ?? "N/A"),
                      ),

                      ListTile(
                        leading: Icon(Icons.group),
                        title: Text("Section: ${student!["section"] ?? "N/A"}"),
                      ),

                      if (student!["studentId"] != null)
                        ListTile(
                          leading: Icon(Icons.badge),
                          title: Text("ID: ${student!["studentId"]}"),
                        ),

                      if (student!["phone"] != null)
                        ListTile(
                          leading: Icon(Icons.phone),
                          title: Text(student!["phone"]),
                        ),
                    ],
                  ),
                ),
    );
  }
}
