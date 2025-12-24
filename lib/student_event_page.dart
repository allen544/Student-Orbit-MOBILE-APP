import 'package:flutter/material.dart';
import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'config.dart';
import 'student_event_detail_page.dart';

class StudentEventPage extends StatefulWidget {
  final String studentName;
  final String studentEmail;

  const StudentEventPage({required this.studentName, required this.studentEmail});

  @override
  _StudentEventPageState createState() => _StudentEventPageState();
}

class _StudentEventPageState extends State<StudentEventPage> {
  List<dynamic> events = [];
  bool loading = true;

  // design colors (adjust if you want a different palette)
  final Color pageBg = const Color(0xFFFBF8FF);
  final Color cardBg = Colors.white;
  final Color primaryAccent = const Color(0xFF5B66F6);
  final Color subtitleColor = const Color(0xFF6B6B6B);
  final Color borderColor = const Color(0xFFECECF5);

  @override
  void initState() {
    super.initState();
    fetchEvents();
  }

  Future<void> fetchEvents() async {
    setState(() => loading = true);
    var url = Uri.parse(AppConfig.endpoint("/events?status=active"));
    try {
      var res = await http.get(url);

      if (res.statusCode == 200) {
        var data = jsonDecode(res.body);
        setState(() {
          events = data["events"] ?? [];
          loading = false;
        });
      } else {
        setState(() => loading = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Failed to load events")));
      }
    } catch (e) {
      setState(() => loading = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Failed to load events: $e")));
    }
  }

  Future<void> rsvpEvent(String eventId, String status) async {
    final rsvpData = {
      "event_id": eventId,
      "student_name": widget.studentName,
      "student_email": widget.studentEmail,
      "status": status
    };

    try {
      var res = await http.post(
        Uri.parse(AppConfig.endpoint("/rsvp")),
        headers: {"Content-Type": "application/json"},
        body: jsonEncode(rsvpData),
      );

      if (res.statusCode == 200 || res.statusCode == 201) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("✅ RSVP Successful! Check your email.")));
      } else {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("❌ RSVP Failed")));
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("❌ RSVP Failed: $e")));
    }
  }

  /// Returns a widget to use as the ListTile leading.
  /// If the event has a valid base64 image, show it as a small thumbnail.
  /// Otherwise show the default icon.
  Widget _buildThumbnail(dynamic e) {
    final dynamic img = e?["image"];

    final double thumbW = 68;
    final double thumbH = 68;
    final borderRadius = BorderRadius.circular(10.0);

    if (img != null && img.toString().trim().isNotEmpty) {
      try {
        final Uint8List bytes = base64Decode(img);
        return Container(
          width: thumbW,
          height: thumbH,
          decoration: BoxDecoration(
            borderRadius: borderRadius,
            color: Colors.grey[50],
            border: Border.all(color: borderColor),
            boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 6, offset: Offset(0, 3))],
          ),
          child: ClipRRect(
            borderRadius: borderRadius,
            child: Image.memory(
              bytes,
              width: thumbW,
              height: thumbH,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) {
                return Container(
                  alignment: Alignment.center,
                  child: Icon(Icons.event, color: primaryAccent, size: 30),
                );
              },
            ),
          ),
        );
      } catch (e) {
        return Container(
          width: thumbW,
          height: thumbH,
          decoration: BoxDecoration(
            borderRadius: borderRadius,
            color: Colors.grey[50],
            border: Border.all(color: borderColor),
          ),
          child: Icon(Icons.event, color: primaryAccent, size: 30),
        );
      }
    } else {
      return Container(
        width: thumbW,
        height: thumbH,
        decoration: BoxDecoration(
          borderRadius: borderRadius,
          color: Colors.grey[50],
          border: Border.all(color: borderColor),
        ),
        child: Icon(Icons.event, color: primaryAccent, size: 30),
      );
    }
  }

  Widget _buildCardItem(BuildContext context, dynamic e) {
    return InkWell(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => StudentEventDetailPage(
              event: e,
              studentName: widget.studentName,
              studentEmail: widget.studentEmail,
            ),
          ),
        );
      },
      borderRadius: BorderRadius.circular(14),
      child: Container(
        margin: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        padding: EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: borderColor),
          boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 8, offset: Offset(0, 4))],
        ),
        child: Row(
          children: [
            // thumbnail
            _buildThumbnail(e),

            SizedBox(width: 12),

            // title + subtitle
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    e["event_name"] ?? "Untitled event",
                    style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700, color: Colors.black87),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),

                  SizedBox(height: 6),

                  Text(
                    "${e["event_date"] ?? ""} • ${e["event_location"] ?? ""}",
                    style: TextStyle(fontSize: 13.5, color: subtitleColor),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),

            SizedBox(width: 8),

            // trailing chevron
            Icon(Icons.chevron_right, color: Colors.grey[500]),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: pageBg,
      appBar: AppBar(
        title: Text("Events"),
        elevation: 0,
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
      ),
      body: loading
          ? Center(child: CircularProgressIndicator())
          : events.isEmpty
              ? Center(child: Text("No events found"))
              : ListView.builder(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  itemCount: events.length,
                  itemBuilder: (context, index) {
                    final e = events[index];
                    return _buildCardItem(context, e);
                  },
                ),
    );
  }
}