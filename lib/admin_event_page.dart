import 'package:flutter/material.dart';
import 'dart:convert';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'dart:io';
import 'config.dart';

class AdminEventPage extends StatefulWidget {
  @override
  _AdminEventPageState createState() => _AdminEventPageState();
}

class _AdminEventPageState extends State<AdminEventPage> {
  List<dynamic> events = [];
  bool loading = true;

  final nameCtrl = TextEditingController();
  final descCtrl = TextEditingController();
  final deptCtrl = TextEditingController();
  final locCtrl = TextEditingController();
  final emailCtrl = TextEditingController();
  final dateCtrl = TextEditingController();
  final timeCtrl = TextEditingController();

  String? base64Image;
  File? selectedImage;

  // Edit state: if non-null we're editing an existing event
  String? editingId;

  // New: date/time state (kept separate but we still keep the original controllers)
  DateTime? _fromDate;
  DateTime? _toDate;
  TimeOfDay? _fromTime;
  TimeOfDay? _toTime;

  // Email validation error
  String? emailError;

  @override
  void initState() {
    super.initState();
    fetchEvents();
  }

  // Reload the whole page: clear forms and refresh data without replacing the route
  Future<void> _reloadPage() async {
    // clear current inputs/state
    clearFields();
    setState(() {
      editingId = null;
      loading = true; // show loader while re-fetching
    });

    // Re-fetch events and update UI
    await fetchEvents();

    // try to scroll to top if there's a primary ScrollController available (optional)
    try {
      final primary = PrimaryScrollController.of(context);
      if (primary.hasClients) {
        primary.jumpTo(0);
      }
    } catch (_) {
      // ignore if no primary controller
    }
  }

  // Pick image and convert to base64
  Future<void> pickImage() async {
    final ImagePicker picker = ImagePicker();
    final XFile? image = await picker.pickImage(source: ImageSource.gallery);
    if (image == null) return;

    final bytes = await File(image.path).readAsBytes();
    setState(() {
      selectedImage = File(image.path);
      base64Image = base64Encode(bytes);
    });
  }

  // Fetch all events
  Future<void> fetchEvents() async {
    setState(() => loading = true);
    var url = Uri.parse(AppConfig.endpoint("/events"));
    var res = await http.get(url);

    if (res.statusCode == 200) {
      var data = jsonDecode(res.body);
      setState(() {
        events = data["events"];
        loading = false;
      });
    } else {
      setState(() => loading = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Failed to load events")));
    }
  }

  // simple email validator
  bool _isValidEmail(String value) {
    final v = value.trim();
    if (v.isEmpty) return false;
    final pattern =
        r'^[a-zA-Z0-9]+([._%+-]?[a-zA-Z0-9]+)*@[a-zA-Z0-9-]+(\.[a-zA-Z]{2,})+$';
    return RegExp(pattern).hasMatch(v);
  }

  // Create event OR update if editingId is set
  Future<void> createEvent() async {
    // keep original validation but additionally require picked values
    if (nameCtrl.text.isEmpty || dateCtrl.text.isEmpty || timeCtrl.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Fill all required fields")));
      return;
    }

    // email validation
    if (!_isValidEmail(emailCtrl.text)) {
      setState(() {
        emailError = "Enter a valid email";
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Please enter a valid contact email")),
      );
      return;
    }

    final eventData = {
      "event_name": nameCtrl.text,
      "event_desc": descCtrl.text,
      "event_date": dateCtrl.text,
      "event_time": timeCtrl.text,
      "event_location": locCtrl.text,
      "department": deptCtrl.text,
      "contact_email": emailCtrl.text,
      "event_status": "active",
      "image": base64Image // 🔹 added base64 image
    };

    // If editingId is set -> update flow (PUT), else create (POST)
    if (editingId != null) {
      // Update existing event
      var res = await http.put(
        Uri.parse(AppConfig.endpoint("/events/$editingId")),
        headers: {"Content-Type": "application/json"},
        body: jsonEncode(eventData),
      );

      if (res.statusCode == 200) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("✅ Event updated")));
        clearFields();
        setState(() => editingId = null);
        fetchEvents();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("❌ Failed to update event")));
      }
    } else {
      var res = await http.post(
        Uri.parse(AppConfig.endpoint("/events")),
        headers: {"Content-Type": "application/json"},
        body: jsonEncode(eventData),
      );

      if (res.statusCode == 201) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("✅ Event created")));
        clearFields();
        fetchEvents();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("❌ Failed to create event")));
      }
    }
  }

  // Delete event
  Future<void> deleteEvent(String id) async {
    var url = Uri.parse(AppConfig.endpoint("/events/$id"));
    var res = await http.delete(url);

    if (res.statusCode == 200) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("🗑️ Event deleted")));
      fetchEvents();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("❌ Failed to delete event")));
    }
  }

  void clearFields() {
    nameCtrl.clear();
    descCtrl.clear();
    deptCtrl.clear();
    locCtrl.clear();
    emailCtrl.clear();
    dateCtrl.clear();
    timeCtrl.clear();
    base64Image = null;
    selectedImage = null;
    emailError = null;

    // clear pickers too
    _fromDate = null;
    _toDate = null;
    _fromTime = null;
    _toTime = null;
  }

  // Start editing an event: prefill the form with event data
  void _startEdit(Map<String, dynamic> e) {
    setState(() {
      editingId = e["_id"];
      nameCtrl.text = e["event_name"] ?? "";
      descCtrl.text = e["event_desc"] ?? "";
      deptCtrl.text = e["department"] ?? "";
      locCtrl.text = e["event_location"] ?? "";
      emailCtrl.text = e["contact_email"] ?? "";
      emailError = null;

      // Attempt to preserve any date/time formatting provided by backend
      if (e["event_date"] != null) {
        dateCtrl.text = e["event_date"];
      } else if (e["start_date"] != null && e["end_date"] != null) {
        dateCtrl.text = "${e["start_date"]} → ${e["end_date"]}";
      }

      if (e["event_time"] != null) {
        timeCtrl.text = e["event_time"];
      } else if (e["start_time"] != null && e["end_time"] != null) {
        timeCtrl.text = "${e["start_time"]} → ${e["end_time"]}";
      }

      // If there's an image base64, keep it for update preview/upload
      if (e["image"] != null) {
        try {
          // Validate base64 by attempting a decode
          base64Decode(e["image"]);
          base64Image = e["image"];
          selectedImage = null; // keep null so preview uses Image.memory in list
        } catch (_) {
          base64Image = null;
          selectedImage = null;
        }
      } else {
        base64Image = null;
        selectedImage = null;
      }
    });
  }

  // 🔹 View RSVP List
  Future<void> viewRSVPList(String eventId) async {
    var res = await http.get(Uri.parse(AppConfig.endpoint("/rsvp/$eventId")));
    if (res.statusCode == 200) {
      var data = jsonDecode(res.body);
      List<dynamic> rsvps = data["rsvps"];

      showDialog(
        context: context,
        builder: (_) => AlertDialog(
          title: Text("RSVP List"),
          content: rsvps.isEmpty
              ? Text("No students have RSVP'd yet.")
              : Container(
                  width: double.maxFinite,
                  height: 300,
                  child: ListView.builder(
                    itemCount: rsvps.length,
                    itemBuilder: (ctx, i) {
                      final r = rsvps[i];
                      return ListTile(
                        title: Text(r["student_name"]),
                        subtitle: Text(r["student_email"]),
                        leading: Icon(Icons.person),
                      );
                    },
                  ),
                ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: Text("Close")),
          ],
        ),
      );
    }
  }

  // ---------------- Date & Time pickers (exact method you requested) ----------------

  Future<void> _pickDate(BuildContext context, bool isFrom) async {
    final DateTime now = DateTime.now();
    final DateTime initial = isFrom ? (_fromDate ?? now) : (_toDate ?? _fromDate ?? now);
    final DateTime first = isFrom ? now : (_fromDate ?? now);
    final DateTime last = DateTime(2030);

    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first, // key: prevents selecting older dates
      lastDate: last,
    );

    if (picked != null) {
      setState(() {
        if (isFrom) {
          _fromDate = picked;

          // If toDate exists but is before new fromDate, clear it and inform user
          if (_toDate != null && _toDate!.isBefore(_fromDate!)) {
            _toDate = null;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text("To Date reset — must be after From Date ⚠")),
            );
            // keep dateCtrl in sync: update to show the selected start or combined range
            dateCtrl.text = _formatDate(_fromDate);
          } else {
            dateCtrl.text = _formatDate(_fromDate);
          }
        } else {
          // Ensure To Date is not before From Date
          if (_fromDate != null && picked.isBefore(_fromDate!)) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text("To Date cannot be before From Date ⚠")),
            );
            return;
          }
          _toDate = picked;

          // Set the dateCtrl to show a combined range for clarity (you still keep backing controllers)
          if (_fromDate != null) {
            dateCtrl.text = "${_formatDate(_fromDate)} → ${_formatDate(_toDate)}";
          } else {
            dateCtrl.text = _formatDate(_toDate);
          }
        }
      });
    }
  }

  Future<void> _pickTime(BuildContext context, bool isFrom) async {
    final TimeOfDay initial = isFrom ? (_fromTime ?? TimeOfDay.now()) : (_toTime ?? _fromTime ?? TimeOfDay.now());
    final TimeOfDay? picked = await showTimePicker(context: context, initialTime: initial);

    if (picked != null) {
      setState(() {
        if (isFrom) {
          _fromTime = picked;

          // If end time exists and same date and end time is before start time, clear end time
          if (_toTime != null && _fromDate != null && _toDate != null && _fromDate == _toDate) {
            final s = DateTime(0, 0, 0, _fromTime!.hour, _fromTime!.minute);
            final e = DateTime(0, 0, 0, _toTime!.hour, _toTime!.minute);
            if (e.isBefore(s)) {
              _toTime = null;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text("To Time reset — must be after From Time ⚠")),
              );
            }
          }
        } else {
          // If start time exists and same date and end is before start, block
          if (_fromTime != null && _fromDate != null && _toDate != null && _fromDate == _toDate) {
            final s = DateTime(0, 0, 0, _fromTime!.hour, _fromTime!.minute);
            final e = DateTime(0, 0, 0, picked.hour, picked.minute);
            if (e.isBefore(s)) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text("To Time cannot be before From Time ⚠")),
              );
              return;
            }
          }
          _toTime = picked;
        }

        // Keep timeCtrl text showing a combined range if both set, else single
        if (_fromTime != null && _toTime != null) {
          timeCtrl.text = "${_formatTime(_fromTime)} → ${_formatTime(_toTime)}";
        } else if (_fromTime != null) {
          timeCtrl.text = _formatTime(_fromTime);
        } else if (_toTime != null) {
          timeCtrl.text = _formatTime(_toTime);
        }
      });
    }
  }

  // Simple formatters (no extra packages)
  String _formatDate(DateTime? d) {
    if (d == null) return "Select";
    final yyyy = d.year.toString().padLeft(4, '0');
    final mm = d.month.toString().padLeft(2, '0');
    final dd = d.day.toString().padLeft(2, '0');
    return "$yyyy-$mm-$dd";
  }

  String _formatTime(TimeOfDay? t) {
    if (t == null) return "Select";
    final hour = t.hourOfPeriod == 0 ? 12 : t.hourOfPeriod;
    final minute = t.minute.toString().padLeft(2, '0');
    final period = t.period == DayPeriod.am ? "AM" : "PM";
    return "$hour:$minute $period";
  }

  Widget _datePickerTile(String label, String value, VoidCallback onTap, IconData icon) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.grey.shade400),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(label, style: TextStyle(fontSize: 12, color: Colors.black54)),
                SizedBox(height: 4),
                Text(value, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
              ]),
              Icon(icon, size: 18, color: Colors.grey),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text("Admin – Manage Events"),
        actions: [IconButton(onPressed: _reloadPage, icon: Icon(Icons.refresh))],
      ),
      body: loading
          ? Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text("➕ Create New Event", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  SizedBox(height: 10),

                  // Event Form
                  TextField(controller: nameCtrl, decoration: InputDecoration(labelText: "Event Name")),
                  TextField(controller: descCtrl, decoration: InputDecoration(labelText: "Description")),
                  TextField(controller: deptCtrl, decoration: InputDecoration(labelText: "Department")),
                  TextField(controller: locCtrl, decoration: InputDecoration(labelText: "Location")),
                  TextField(
                    controller: emailCtrl,
                    decoration: InputDecoration(
                      labelText: "Contact Email",
                      errorText: emailError,
                    ),
                    keyboardType: TextInputType.emailAddress,
                    onChanged: (value) {
                      setState(() {
                        if (_isValidEmail(value)) {
                          emailError = null;
                        } else {
                          emailError = "Enter a valid email";
                        }
                      });
                    },
                  ),

                  // REPLACED date/time textfields with picker tiles (keeps dateCtrl/timeCtrl in sync)
                  SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _datePickerTile(
                          "From Date",
                          _fromDate != null ? _formatDate(_fromDate) : "Select",
                          () => _pickDate(context, true),
                          Icons.calendar_today,
                        ),
                      ),
                      SizedBox(width: 10),
                      Expanded(
                        child: _datePickerTile(
                          "To Date",
                          _toDate != null ? _formatDate(_toDate) : "Select",
                          () => _pickDate(context, false),
                          Icons.calendar_today,
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _datePickerTile(
                          "From Time",
                          _fromTime != null ? _formatTime(_fromTime) : "Select",
                          () => _pickTime(context, true),
                          Icons.access_time,
                        ),
                      ),
                      SizedBox(width: 10),
                      Expanded(
                        child: _datePickerTile(
                          "To Time",
                          _toTime != null ? _formatTime(_toTime) : "Select",
                          () => _pickTime(context, false),
                          Icons.access_time,
                        ),
                      ),
                    ],
                  ),

                  SizedBox(height: 10),
                  GestureDetector(
                    onTap: pickImage,
                    child: Container(
                      height: 150,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.grey),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: selectedImage == null
                          ? Center(child: Text("Tap to upload image"))
                          : Image.file(selectedImage!, fit: BoxFit.cover),
                    ),
                  ),

                  SizedBox(height: 10),
                  ElevatedButton.icon(
                    onPressed: createEvent,
                    icon: Icon(Icons.save),
                    label: Text("Create Event"),
                    style: ElevatedButton.styleFrom(minimumSize: Size(double.infinity, 45)),
                  ),

                  Divider(height: 30),
                  Text("📋 All Events", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),

                  Column(
                    children: events.map<Widget>((e) {
                      final imageWidget = e["image"] != null
                          ? ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: SizedBox(
                                width: 64,
                                height: 64,
                                child: Image.memory(
                                  base64Decode(e["image"]),
                                  width: 64,
                                  height: 64,
                                  fit: BoxFit.cover,
                                ),
                              ),
                            )
                          : Container(
                              width: 64,
                              height: 64,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(8),
                                color: Colors.grey.shade200,
                              ),
                              child: Icon(Icons.event, size: 32, color: Colors.grey.shade700),
                            );

                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6.0),
                        child: Card(
                          margin: EdgeInsets.zero,
                          child: ListTile(
                            contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            leading: imageWidget,
                            title: Text(
                              e["event_name"] ?? "",
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                            subtitle: Text(
                              "${e["event_date"] ?? ""} • ${e["event_location"] ?? ""}",
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                // Edit
                                IconButton(
                                  icon: Icon(Icons.edit, color: Colors.orange),
                                  onPressed: () => _startEdit(e),
                                  tooltip: "Edit",
                                ),
                                // RSVP
                                IconButton(
                                  icon: Icon(Icons.people, color: Colors.blue),
                                  onPressed: () => viewRSVPList(e["_id"]),
                                  tooltip: "View RSVPs",
                                ),
                                // Delete
                                IconButton(
                                  icon: Icon(Icons.delete, color: Colors.red),
                                  onPressed: () => deleteEvent(e["_id"]),
                                  tooltip: "Delete",
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
    );
  }
}
