import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'config.dart'; // ✅ import config.dart

class LeaveHistoryPage extends StatefulWidget {
  final String email; // ✅ Pass student email when opening page

  LeaveHistoryPage({required this.email});

  @override
  _LeaveHistoryPageState createState() => _LeaveHistoryPageState();
}

class _LeaveHistoryPageState extends State<LeaveHistoryPage> {
  List<dynamic> leaveHistory = [];
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    fetchLeaveHistory();
  }

  Future<void> fetchLeaveHistory() async {
    try {
      final url = Uri.parse(
        AppConfig.endpoint("/leave/history?email=${widget.email}"), // ✅ using AppConfig.endpoint
      );
      final response = await http.get(url);

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        // ✅ Extract only "applications" array
        final List<dynamic> apps = data["applications"] ?? [];

        setState(() {
          leaveHistory = apps;
          isLoading = false;
        });
      } else {
        throw Exception("Failed to fetch leave history");
      }
    } catch (e) {
      print("Error fetching leave history: $e");
      setState(() {
        leaveHistory = [];
        isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text("Leave History"),
        backgroundColor: Colors.blueAccent,
      ),
      body: isLoading
          ? Center(child: CircularProgressIndicator())
          : leaveHistory.isEmpty
              ? Center(child: Text("No leave applications found"))
              : ListView.builder(
                  itemCount: leaveHistory.length,
                  itemBuilder: (context, index) {
                    final app = leaveHistory[index];
                    return Card(
                      margin: EdgeInsets.all(10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      elevation: 4,
                      child: ListTile(
                        leading: Icon(Icons.event_note, color: Colors.blue),
                        title: Text(
                          "From: ${app['from_date']} → To: ${app['to_date']}",
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(height: 5),
                            Text("Reason: ${app['reason']}"),
                            Text("Type: ${app['type']}"),
                            Text("Email: ${app['email']}"),
                            Text("Status: ${app['status']}"),
                            Text("Applied At: ${app['appliedAt']}"),
                          ],
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}
