import 'package:flutter/material.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'config.dart';

class StudentEventDetailPage extends StatefulWidget {
  final Map<String, dynamic> event;
  final String studentName;
  final String studentEmail;

  const StudentEventDetailPage({
    required this.event,
    required this.studentName,
    required this.studentEmail,
  });

  @override
  _StudentEventDetailPageState createState() => _StudentEventDetailPageState();
}

class _StudentEventDetailPageState extends State<StudentEventDetailPage> {
  String currentStatus = "none"; // can be: going / not going / none
  bool loading = false;

  @override
  void initState() {
    super.initState();
    fetchCurrentRSVP();
  }

  // 🔹 Fetch current RSVP status for the student (if exists)
  Future<void> fetchCurrentRSVP() async {
    try {
      var url = Uri.parse(AppConfig.endpoint("/rsvp/${widget.event["_id"]}"));
      var res = await http.get(url);
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        final rsvps = data["rsvps"] as List;
        for (var r in rsvps) {
          if (r["student_email"] == widget.studentEmail) {
            setState(() => currentStatus = r["status"]);
            break;
          }
        }
      }
    } catch (e) {
      print("Error fetching RSVP: $e");
    }
  }

  // 🔹 Handle RSVP Toggle
  Future<void> toggleRSVP() async {
    setState(() => loading = true);
    String newStatus = currentStatus == "going" ? "not going" : "going";

    final rsvpData = {
      "event_id": widget.event["_id"],
      "student_name": widget.studentName,
      "student_email": widget.studentEmail,
      "status": newStatus
    };

    var res = await http.post(
      Uri.parse(AppConfig.endpoint("/rsvp")),
      headers: {"Content-Type": "application/json"},
      body: jsonEncode(rsvpData),
    );

    setState(() {
      loading = false;
      currentStatus = newStatus;
    });

    if (res.statusCode == 200 || res.statusCode == 201) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(newStatus == "going"
            ? "✅ RSVP Successful! You’re going to this event."
            : "❌ You’ve changed your status to not going."),
      ));
    } else {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text("Something went wrong!")));
    }
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.event;
    final img = e["image"];

    final isGoing = currentStatus == "going";

    return Scaffold(
      appBar: AppBar(title: Text(e["event_name"])),
      body: loading
          ? Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (img != null)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(15),
                      child: Image.memory(
                        base64Decode(img),
                        width: double.infinity,
                        height: 220,
                        fit: BoxFit.cover,
                      ),
                    ),
                  SizedBox(height: 20),
                  Text(e["event_name"],
                      style:
                          TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
                  SizedBox(height: 10),
                  Text(e["event_desc"], style: TextStyle(fontSize: 16)),
                  SizedBox(height: 15),
                  Divider(),
                  Text("📍 Location: ${e["event_location"]}"),
                  Text("📅 Date: ${e["event_date"]}"),
                  Text("🕒 Time: ${e["event_time"]}"),
                  Text("🏫 Department: ${e["department"]}"),
                  Text("📧 Contact: ${e["contact_email"]}"),
                  SizedBox(height: 30),
                  Center(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor:
                            isGoing ? Colors.redAccent : Colors.green,
                        minimumSize: Size(double.infinity, 50),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                      ),
                      icon: Icon(
                          isGoing ? Icons.cancel : Icons.event_available,
                          color: Colors.white),
                      label: Text(
                        isGoing ? "Cancel RSVP (Not Going)" : "RSVP Now",
                        style: TextStyle(color: Colors.white, fontSize: 16),
                      ),
                      onPressed: toggleRSVP,
                    ),
                  ),
                  SizedBox(height: 10),
                  Center(
                    child: Text(
                      "Current Status: ${currentStatus == 'none' ? 'Not RSVPed yet' : currentStatus}",
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color:
                            isGoing ? Colors.green : Colors.redAccent,
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}
