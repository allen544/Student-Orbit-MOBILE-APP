import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'leave_history_page.dart';
import 'config.dart'; // ✅ Import config.dart
import 'package:file_picker/file_picker.dart'; // <-- added
import 'dart:typed_data'; // <-- added

class LeaveApplicationPage extends StatefulWidget {
  final String name, email, course, section;

  LeaveApplicationPage({
    required this.name,
    required this.email,
    required this.course,
    required this.section,
  });

  @override
  _LeaveApplicationPageState createState() => _LeaveApplicationPageState();
}

class _LeaveApplicationPageState extends State<LeaveApplicationPage> {
  final _formKey = GlobalKey<FormState>();
  String _applicationType = "Leave";
  DateTime? _fromDate;
  DateTime? _toDate;
  String? _proof;
  String? _reason;

  // new helper fields for uploaded proof
  String? _proofName;    // filename
  String? _proofMime;    // mime type
  Uint8List? _proofBytes; // raw bytes (for preview)

  // ✅ Updated date picker with validation logic
  Future<void> _pickDate(BuildContext context, bool isFrom) async {
    final DateTime now = DateTime.now();
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: now, // ✅ from today onwards
      lastDate: DateTime(2030),
    );

    if (picked != null) {
      setState(() {
        if (isFrom) {
          _fromDate = picked;

          // ✅ Reset To Date if it's before From Date
          if (_toDate != null && _toDate!.isBefore(_fromDate!)) {
            _toDate = null;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text("To Date reset — must be after From Date ⚠")),
            );
          }
        } else {
          // ✅ Ensure To Date is not before From Date
          if (_fromDate != null && picked.isBefore(_fromDate!)) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text("To Date cannot be before From Date ⚠")),
            );
            return;
          }
          _toDate = picked;
        }
      });
    }
  }

  // NEW: file picker for proof (image/pdf)
  Future<void> _pickProof() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'png', 'jpg', 'jpeg'],
        withData: true,
      );

      if (result == null) return; // user cancelled

      final file = result.files.single;
      final bytes = file.bytes;
      final name = file.name;
      if (bytes == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Unable to read selected file.")),
        );
        return;
      }

      // optional file size limit (5 MB)
      final maxBytes = 5 * 1024 * 1024;
      if (bytes.length > maxBytes) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("File too large (max 5 MB).")),
        );
        return;
      }

      final ext = name.contains('.') ? name.split('.').last.toLowerCase() : '';
      final mime = ext == 'pdf' ? 'application/pdf' : (ext.isNotEmpty ? 'image/$ext' : 'application/octet-stream');

      setState(() {
        _proofBytes = bytes;
        _proofName = name;
        _proofMime = mime;
        _proof = base64Encode(bytes); // reuse existing _proof field to send in JSON
      });
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error picking file: $e")),
      );
    }
  }

  Future<void> _submitApplication() async {
    if (_formKey.currentState!.validate()) {
      if (_fromDate == null || _toDate == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Please select both From and To dates ⚠")),
        );
        return;
      }

      final url = Uri.parse(AppConfig.endpoint("/leave"));

      final body = {
        "name": widget.name,
        "email": widget.email,
        "course": widget.course,
        "section": widget.section,
        "type": _applicationType,
        "fromDate": _fromDate!.toIso8601String(),
        "toDate": _toDate!.toIso8601String(),
        "reason": _reason ?? "",
        "proof": _applicationType == "OD" ? (_proof ?? "") : ""
      };

      try {
        final response = await http.post(
          url,
          headers: {"Content-Type": "application/json"},
          body: jsonEncode(body),
        );

        if (response.statusCode == 200) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text("Application Submitted Successfully ✅")),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text("Failed to Submit ❌")),
          );
        }
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Error: $e")),
        );
      }
    }
  }

  void _openHistory() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => LeaveHistoryPage(email: widget.email),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9F8FF),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          "Leave Application",
          style: TextStyle(color: Colors.black, fontWeight: FontWeight.w600),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.black),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.history, color: Colors.black54),
            onPressed: _openHistory,
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ===== Student Details =====
              const Text(
                "Student Details",
                style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                        color: Colors.grey.withOpacity(0.2),
                        blurRadius: 6,
                        offset: const Offset(0, 4))
                  ],
                ),
                child: Column(
                  children: [
                    _infoRow(Icons.person, "Name", widget.name),
                    _infoRow(Icons.school, "Course", widget.course),
                    _infoRow(Icons.people, "Section", widget.section),
                  ],
                ),
              ),
              const SizedBox(height: 25),

              // ===== Application Details =====
              const Text(
                "Application Details",
                style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87),
              ),
              const SizedBox(height: 12),

              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                        color: Colors.grey.withOpacity(0.2),
                        blurRadius: 6,
                        offset: const Offset(0, 4))
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    DropdownButtonFormField<String>(
                      value: _applicationType,
                      decoration: const InputDecoration(
                        labelText: "Application Type",
                        border: OutlineInputBorder(
                            borderRadius:
                                BorderRadius.all(Radius.circular(12))),
                      ),
                      items: ["Leave", "OD"]
                          .map((type) => DropdownMenuItem(
                                value: type,
                                child: Text(type),
                              ))
                          .toList(),
                      onChanged: (value) {
                        setState(() => _applicationType = value!);
                      },
                    ),
                    const SizedBox(height: 16),

                    // From and To Date
                    Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            onTap: () => _pickDate(context, true),
                            child: _datePickerTile(
                              "From Date",
                              _fromDate != null
                                  ? _fromDate!
                                      .toLocal()
                                      .toString()
                                      .split(' ')[0]
                                  : "Select",
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: GestureDetector(
                            onTap: () => _pickDate(context, false),
                            child: _datePickerTile(
                              "To Date",
                              _toDate != null
                                  ? _toDate!
                                      .toLocal()
                                      .toString()
                                      .split(' ')[0]
                                  : "Select",
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 16),
                    TextFormField(
                      decoration: const InputDecoration(
                        labelText: "Reason for application...",
                        border: OutlineInputBorder(
                            borderRadius:
                                BorderRadius.all(Radius.circular(12))),
                      ),
                      validator: (val) => val == null || val.isEmpty
                          ? "Please enter reason"
                          : null,
                      onChanged: (val) => _reason = val,
                      maxLines: 3,
                    ),

                    if (_applicationType == "OD") ...[
                      const SizedBox(height: 16),
                      // REPLACED: simple TextFormField -> file upload UI
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: _proofName != null
                                ? Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        "Selected proof:",
                                        style: TextStyle(
                                            fontSize: 13, color: Colors.black54),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        _proofName!,
                                        style: TextStyle(
                                            fontWeight: FontWeight.w600),
                                      ),
                                      const SizedBox(height: 8),
                                      if (_proofMime != null &&
                                          _proofMime!.startsWith('image/') &&
                                          _proofBytes != null)
                                        // image preview
                                        Container(
                                          constraints: BoxConstraints(
                                            maxHeight: 100,
                                          ),
                                          child: Image.memory(_proofBytes!),
                                        )
                                      else
                                        // icon for pdf / non-image
                                        Row(
                                          children: [
                                            Icon(Icons.picture_as_pdf, size: 28, color: Colors.grey),
                                            const SizedBox(width: 8),
                                            Text(
                                              _proofMime ?? '',
                                              style: TextStyle(color: Colors.black54),
                                            ),
                                          ],
                                        ),
                                    ],
                                  )
                                : Text(
                                    "No proof selected",
                                    style: TextStyle(color: Colors.black54),
                                  ),
                          ),
                          const SizedBox(width: 12),
                          ElevatedButton.icon(
                            onPressed: _pickProof,
                            icon: Icon(Icons.upload_file),
                            label: Text("Upload"),
                            style: ElevatedButton.styleFrom(
                              padding: EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),

              const SizedBox(height: 30),

              // ===== Submit Button =====
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _submitApplication,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF4F6EF7),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  child: const Text(
                    "SUBMIT APPLICATION",
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _infoRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6.0),
      child: Row(
        children: [
          Icon(icon, color: Colors.black54, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              "$label: ",
              style: const TextStyle(
                  color: Colors.black87, fontWeight: FontWeight.w500),
            ),
          ),
          Text(
            value,
            style: const TextStyle(
                color: Colors.black, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }

  Widget _datePickerTile(String label, String dateText) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade400),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label,
                style:
                    const TextStyle(fontSize: 12, color: Colors.black54)),
            Text(dateText,
                style: const TextStyle(
                    fontSize: 15, fontWeight: FontWeight.w600)),
          ]),
          const Icon(Icons.calendar_today, size: 18, color: Colors.grey),
        ],
      ),
    );
  }
}
