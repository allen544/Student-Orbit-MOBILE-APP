import 'package:flutter/material.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'config.dart'; // 👈 import your common config

class AdminTimetablePage extends StatefulWidget {
  @override
  _AdminTimetablePageState createState() => _AdminTimetablePageState();
}

class _AdminTimetablePageState extends State<AdminTimetablePage> {
  final TextEditingController courseController = TextEditingController();
  final TextEditingController sectionController = TextEditingController();

  final List<String> days = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"];
  final List<String> times = [
    "9:00 - 10:00",
    "10:00 - 11:00",
    "11:15 - 12:15",
    "12:15 - 1:15",
    "2:00 - 3:00",
    "3:00 - 4:00",
    "4:00 - 5:00",
  ];

  late List<Map<String, dynamic>> timetable;
  List<dynamic> allTimetables = []; // for admin view

  @override
  void initState() {
    super.initState();
    resetTimetable();
    fetchAllTimetables();
  }

  void resetTimetable() {
    timetable = List.generate(days.length, (dayIndex) {
      return {
        "day": days[dayIndex],
        "periods": List.generate(times.length, (periodIndex) {
          return {"time": times[periodIndex], "subject": "", "faculty": ""};
        })
      };
    });
  }

  void editPeriod(int dayIndex, int periodIndex) {
    TextEditingController subjectCtrl = TextEditingController(text: timetable[dayIndex]["periods"][periodIndex]["subject"]);
    TextEditingController facultyCtrl = TextEditingController(text: timetable[dayIndex]["periods"][periodIndex]["faculty"]);

    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: Text("${days[dayIndex]} – ${times[periodIndex]}"),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: subjectCtrl, decoration: InputDecoration(labelText: "Subject")),
              TextField(controller: facultyCtrl, decoration: InputDecoration(labelText: "Faculty")),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                setState(() {
                  timetable[dayIndex]["periods"][periodIndex]["subject"] = subjectCtrl.text.trim();
                  timetable[dayIndex]["periods"][periodIndex]["faculty"] = facultyCtrl.text.trim();
                });
                Navigator.pop(ctx);
              },
              child: Text("Save"),
            ),
          ],
        );
      },
    );
  }

  Future<void> saveTimetable() async {
    String course = courseController.text.trim();
    String section = sectionController.text.trim();

    if (course.isEmpty || section.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Enter course and section")));
      return;
    }

    var url = Uri.parse(AppConfig.endpoint("/timetable"));
    var response = await http.post(
      url,
      headers: {"Content-Type": "application/json"},
      body: jsonEncode({"course": course, "section": section, "timetable": timetable}),
    );

    print("📤 Sent data: ${jsonEncode({"course": course, "section": section, "timetable": timetable})}");
    print("📥 Response: ${response.statusCode} ${response.body}");

    if (response.statusCode == 201) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("✅ Timetable saved")));
      fetchAllTimetables();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("❌ Failed: ${response.body}")));
    }
  }

  Future<void> fetchAllTimetables() async {
    var url = Uri.parse(AppConfig.endpoint("/timetable/all"));
    var response = await http.get(url);

    if (response.statusCode == 200) {
      var data = jsonDecode(response.body);
      setState(() {
        allTimetables = data["timetables"];
      });
    }
  }

  Future<void> deleteTimetable(String course, String section) async {
    var url = Uri.parse(AppConfig.endpoint("/timetable/delete"));
    var response = await http.delete(
      url,
      headers: {"Content-Type": "application/json"},
      body: jsonEncode({"course": course, "section": section}),
    );

    if (response.statusCode == 200) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("🗑️ Timetable deleted")));
      fetchAllTimetables();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("❌ Delete failed")));
    }
  }

  void loadTimetableForEdit(Map<String, dynamic> data) {
    setState(() {
      courseController.text = data["course"];
      sectionController.text = data["section"];
      timetable = List<Map<String, dynamic>>.from(data["timetable"]);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text("Admin Timetables")),
      body: SingleChildScrollView(
        padding: EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("➕ Add / Edit Timetable", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            SizedBox(height: 10),
            TextField(controller: courseController, decoration: InputDecoration(labelText: "Course", border: OutlineInputBorder())),
            SizedBox(height: 10),
            TextField(controller: sectionController, decoration: InputDecoration(labelText: "Section", border: OutlineInputBorder())),
            SizedBox(height: 20),

            // Timetable Editor
            ListView.builder(
              shrinkWrap: true,
              physics: NeverScrollableScrollPhysics(),
              itemCount: days.length,
              itemBuilder: (ctx, dayIndex) {
                return Card(
                  margin: EdgeInsets.symmetric(vertical: 8),
                  child: ExpansionTile(
                    title: Text(days[dayIndex], style: TextStyle(fontWeight: FontWeight.bold)),
                    children: List.generate(times.length, (periodIndex) {
                      var p = timetable[dayIndex]["periods"][periodIndex];
                      String subject = (p["subject"] ?? "").toString();
                      String faculty = (p["faculty"] ?? "").toString();

                      return ListTile(
                        title: Text("${times[periodIndex]} – ${subject.isEmpty ? "Add Subject" : subject}"),
                        subtitle: Text(faculty.isEmpty ? "Faculty: TBA" : "Faculty: $faculty"),
                        trailing: Icon(Icons.edit, color: Colors.blue),
                        onTap: () => editPeriod(dayIndex, periodIndex),
                      );
                    }),
                  ),
                );
              },
            ),

            SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: saveTimetable,
              icon: Icon(Icons.save),
              label: Text("Save Timetable"),
              style: ElevatedButton.styleFrom(minimumSize: Size(double.infinity, 50)),
            ),

            Divider(height: 40),
            Text("📋 All Timetables", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            ...allTimetables.map((t) {
              return Card(
                child: ListTile(
                  title: Text("${t['course']} - ${t['section']}"),
                  subtitle: Text("Last Updated: ${t['updatedAt'] ?? ''}"),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(icon: Icon(Icons.edit, color: Colors.green), onPressed: () => loadTimetableForEdit(t)),
                      IconButton(icon: Icon(Icons.delete, color: Colors.red), onPressed: () => deleteTimetable(t["course"], t["section"])),
                    ],
                  ),
                ),
              );
            }).toList()
          ],
        ),
      ),
    );
  }
}
