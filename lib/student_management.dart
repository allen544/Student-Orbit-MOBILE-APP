import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'student_management_detail.dart'; // 👈 import detail page
import 'config.dart'; // ✅ import config.dart

class StudentManagementPage extends StatefulWidget {
  @override
  _StudentManagementPageState createState() => _StudentManagementPageState();
}

class _StudentManagementPageState extends State<StudentManagementPage> {
  List<dynamic> students = [];
  bool loading = true;

  @override
  void initState() {
    super.initState();
    fetchStudents();
  }

  Future<void> fetchStudents() async {
    setState(() => loading = true);
    final response = await http.get(Uri.parse("${AppConfig.baseUrl}/students")); // ✅ using config
    if (response.statusCode == 200) {
      setState(() {
        students = json.decode(response.body)["students"];
        loading = false;
      });
    } else {
      setState(() => loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Failed to fetch students")),
      );
    }
  }

  Future<void> deleteStudent(String email) async {
    final response = await http.delete(
      Uri.parse("${AppConfig.baseUrl}/students/delete"), // ✅ using config
      headers: {"Content-Type": "application/json"},
      body: json.encode({"email": email}),
    );
    if (response.statusCode == 200) {
      fetchStudents();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Student deleted")),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error deleting student")),
      );
    }
  }

  Future<void> editStudent(String email, Map<String, String> updates) async {
    final response = await http.put(
      Uri.parse("${AppConfig.baseUrl}/students/update"), // ✅ using config
      headers: {"Content-Type": "application/json"},
      body: json.encode({"email": email, "updates": updates}),
    );
    if (response.statusCode == 200) {
      fetchStudents();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Student updated")),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error updating student")),
      );
    }
  }

  void showEditDialog(Map student) {
    final nameController = TextEditingController(text: student["name"]);
    final emailController = TextEditingController(text: student["email"]);

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text("Edit Student"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameController,
              decoration: InputDecoration(labelText: "Name"),
            ),
            TextField(
              controller: emailController,
              decoration: InputDecoration(labelText: "Email"),
            ),
          ],
        ),
        actions: [
          TextButton(
            child: Text("Cancel"),
            onPressed: () => Navigator.pop(context),
          ),
          ElevatedButton(
            child: Text("Save"),
            onPressed: () {
              editStudent(student["email"], {
                "name": nameController.text,
                "email": emailController.text,
              });
              Navigator.pop(context);
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text("Student Management"),
        actions: [
          IconButton(
            icon: Icon(Icons.refresh),
            onPressed: fetchStudents, // 🔄 refresh button
          ),
        ],
      ),
      body: loading
          ? Center(child: CircularProgressIndicator())
          : ListView.builder(
              itemCount: students.length,
              itemBuilder: (context, index) {
                final student = students[index];
                return Card(
                  margin: EdgeInsets.all(8),
                  child: ListTile(
                    title: Text(student["name"] ?? "Unknown"),
                    subtitle: Text(student["email"] ?? "No email"),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => StudentManagementDetail(
                            email: student["email"], // ✅ fixed param
                          ),
                        ),
                      );
                    },
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: Icon(Icons.edit, color: Colors.blue),
                          onPressed: () => showEditDialog(student),
                        ),
                        IconButton(
                          icon: Icon(Icons.delete, color: Colors.red),
                          onPressed: () => deleteStudent(student["email"]),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}
