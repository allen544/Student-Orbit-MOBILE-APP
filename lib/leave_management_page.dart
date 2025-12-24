import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:typed_data'; // <-- added for image byte checks
import 'config.dart'; // ✅ import config.dart
import 'package:url_launcher/url_launcher.dart'; // <-- added for opening proof URLs

// NEW imports for PDF handling (option B)
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:open_file/open_file.dart';

class LeaveApplicationsPage extends StatefulWidget {
  @override
  _LeaveApplicationsPageState createState() => _LeaveApplicationsPageState();
}

class _LeaveApplicationsPageState extends State<LeaveApplicationsPage> {
  List<dynamic> applications = [];
  bool loading = true;

  @override
  void initState() {
    super.initState();
    fetchApplications();
  }

  Future<void> fetchApplications() async {
    setState(() => loading = true); // ✅ show loader while refreshing
    final res = await http.get(Uri.parse("${AppConfig.baseUrl}/leave/all")); // ✅ using config
    if (res.statusCode == 200) {
      final body = json.decode(res.body);
      setState(() {
        applications = body["applications"] ?? [];
        loading = false;
      });
    } else {
      setState(() {
        applications = [];
        loading = false;
      });
    }
  }

  Future<void> updateStatus(String email, String appliedAt, String status) async {
    final res = await http.post(
      Uri.parse("${AppConfig.baseUrl}/leave/updateStatus"), // ✅ using config
      headers: {"Content-Type": "application/json"},
      body: json.encode({
        "email": email,
        "appliedAt": appliedAt,
        "status": status,
      }),
    );

    if (res.statusCode == 200) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Application $status")),
      );
      fetchApplications();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Failed to update")),
      );
    }
  }

  // ✅ New hide/delete method
  Future<void> hideApplication(String email, String appliedAt) async {
    final res = await http.post(
      Uri.parse("${AppConfig.baseUrl}/leave/hide"), // ✅ using config
      headers: {"Content-Type": "application/json"},
      body: json.encode({
        "email": email,
        "appliedAt": appliedAt,
      }),
    );

    if (res.statusCode == 200) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Application removed from admin view")),
      );
      fetchApplications();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Failed to remove")),
      );
    }
  }

  // helper to extract filename from stored path (handles absolute paths)
  String _getFilename(String? path) {
    if (path == null) return "";
    return path.split(RegExp(r'[\\/]+')).last;
  }

  // helper to check if bytes represent a common image format
  bool _isImageBytes(Uint8List bytes) {
    if (bytes.length < 4) return false;
    // PNG: 89 50 4E 47
    if (bytes[0] == 0x89 && bytes[1] == 0x50 && bytes[2] == 0x4E && bytes[3] == 0x47) return true;
    // JPG/JPEG: FF D8 FF
    if (bytes[0] == 0xFF && bytes[1] == 0xD8) return true;
    // GIF: 'G','I','F'
    if (bytes[0] == 0x47 && bytes[1] == 0x49 && bytes[2] == 0x46) return true;
    // WEBP: 'R','I','F','F' and 'W','E','B','P' appears later — skip for brevity
    return false;
  }

  // NEW: write bytes to temp pdf file and open with native viewer
  Future<void> _openPdfFromBytes(Uint8List bytes, String filenameHint) async {
    try {
      final dir = await getTemporaryDirectory();
      final safeName = (filenameHint.isNotEmpty) ? filenameHint : "proof_${DateTime.now().millisecondsSinceEpoch}.pdf";
      // ensure .pdf extension
      final finalName = safeName.contains('.') ? safeName : '$safeName.pdf';
      final file = File('${dir.path}/$finalName');
      await file.writeAsBytes(bytes, flush: true);
      await OpenFile.open(file.path);
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Failed to open PDF: $e")));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text("Leave Applications"),
        actions: [
          IconButton(
            icon: Icon(Icons.refresh),
            onPressed: fetchApplications, // 🔄 refresh button
            tooltip: "Reload Applications",
          ),
        ],
      ),
      body: loading
          ? Center(child: CircularProgressIndicator())
          : applications.isEmpty
              ? Center(child: Text("No leave applications yet."))
              : ListView.builder(
                  itemCount: applications.length,
                  itemBuilder: (ctx, i) {
                    final app = applications[i];

                    // determine proof filename and URL (if any)
                    final rawProofPath = app['proof_path'];
                    final proofFilename = _getFilename(rawProofPath);
                    final hasProofPath = proofFilename.isNotEmpty;
                    final proofUrl = hasProofPath ? "${AppConfig.baseUrl}/leave/proof/$proofFilename" : null;

                    // << CHANGED: compute DB endpoint URL for proof (uses email + appliedAt)
                    final proofDbUrl = "${AppConfig.baseUrl}/leave/proof_db?email=${Uri.encodeComponent(app['email'])}&appliedAt=${Uri.encodeComponent(app['appliedAt'])}"; // << CHANGED

                    final proofBase64 = (app['proof_base64'] ?? "").toString().trim();
                    final hasProofBase64 = proofBase64.isNotEmpty;

                    return Card(
                      margin: EdgeInsets.all(10),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                      elevation: 4,
                      child: Padding(
                        padding: EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Top row with title and delete button
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    "📌 ${app['name']} (${app['course']} - ${app['section']})",
                                    style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16),
                                  ),
                                ),
                                IconButton(
                                  onPressed: () => hideApplication(
                                      app['email'], app['appliedAt']),
                                  icon: Icon(Icons.delete, color: Colors.red),
                                  tooltip: "Remove from admin view",
                                ),
                              ],
                            ),
                            SizedBox(height: 4),
                            Text("📧 ${app['email']}"),
                            Text("📝 Reason: ${app['reason']}"),
                            Text("📅 From: ${app['from_date']}  To: ${app['to_date']}"),
                            Text("📂 Type: ${app['type']}"),
                            Text(
                              "✅ Status: ${app['status']}",
                              style: TextStyle(
                                  color: app['status'] == "Approved"
                                      ? Colors.green
                                      : app['status'] == "Declined"
                                          ? Colors.red
                                          : Colors.orange),
                            ),
                            Text("🕒 Applied At: ${app['appliedAt']}"),
                            SizedBox(height: 8),

                            // If OD and proof exists show view button
                            if (app['type'] == "OD" && (hasProofBase64 || hasProofPath)) ...[
                              Row(
                                children: [
                                  ElevatedButton.icon(
                                    onPressed: () async {
                                      // priority: base64 preview (if image) -> DB endpoint -> proof_path URL -> fallback message
                                      if (hasProofBase64) {
                                        try {
                                          final bytes = base64Decode(proofBase64);
                                          final isImg = _isImageBytes(bytes);
                                          if (isImg) {
                                            // show image preview dialog
                                            showDialog(
                                              context: context,
                                              builder: (_) => Dialog(
                                                child: Column(
                                                  mainAxisSize: MainAxisSize.min,
                                                  children: [
                                                    Padding(
                                                      padding: const EdgeInsets.all(8.0),
                                                      child: Text("Proof - ${app['name']}", style: TextStyle(fontWeight: FontWeight.bold)),
                                                    ),
                                                    Container(
                                                      constraints: BoxConstraints(maxHeight: 400, maxWidth: 400),
                                                      child: Image.memory(
                                                        bytes,
                                                        errorBuilder: (c, e, s) {
                                                          return Padding(
                                                            padding: const EdgeInsets.all(16.0),
                                                            child: Text("Failed to render image"),
                                                          );
                                                        },
                                                      ),
                                                    ),
                                                    TextButton(
                                                      onPressed: () => Navigator.pop(context),
                                                      child: Text("Close"),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            );
                                            return;
                                          } else {
                                            // not an image (likely PDF). OPEN INLINE IN-APP via temp file (option B)
                                            try {
                                              await _openPdfFromBytes(bytes, (app['proof_filename'] ?? 'proof.pdf'));
                                              return;
                                            } catch (e) {
                                              // fallback to DB endpoint if writing/opening fails
                                              try {
                                                final uriDb = Uri.parse(proofDbUrl); // << CHANGED
                                                if (await canLaunchUrl(uriDb)) {
                                                  await launchUrl(uriDb, mode: LaunchMode.externalApplication);
                                                  return;
                                                }
                                              } catch (e) {}
                                            }

                                            if (proofUrl != null) {
                                              final uri = Uri.parse(proofUrl);
                                              if (await canLaunchUrl(uri)) {
                                                await launchUrl(uri, mode: LaunchMode.externalApplication);
                                                return;
                                              }
                                            }
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              SnackBar(content: Text("Proof is not an image. Please open via admin web or ensure proof is available.")),
                                            );
                                            return;
                                          }
                                        } catch (e) {
                                          // decoding error -> try DB endpoint first, then proof_path
                                          try {
                                            final uriDb = Uri.parse(proofDbUrl); // << CHANGED
                                            if (await canLaunchUrl(uriDb)) {
                                              await launchUrl(uriDb, mode: LaunchMode.externalApplication);
                                              return;
                                            }
                                          } catch (e) {}
                                          if (proofUrl != null) {
                                            final uri = Uri.parse(proofUrl);
                                            if (await canLaunchUrl(uri)) {
                                              await launchUrl(uri, mode: LaunchMode.externalApplication);
                                              return;
                                            }
                                          }
                                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Unable to preview proof.")));
                                          return;
                                        }
                                      }

                                      // if no base64/preview fallback, open DB endpoint if available; else proofUrl
                                      try {
                                        final uriDb = Uri.parse(proofDbUrl); // << CHANGED
                                        if (await canLaunchUrl(uriDb)) {
                                          await launchUrl(uriDb, mode: LaunchMode.externalApplication);
                                          return;
                                        }
                                      } catch (e) {}

                                      if (proofUrl != null) {
                                        final uri = Uri.parse(proofUrl);
                                        if (await canLaunchUrl(uri)) {
                                          await launchUrl(uri, mode: LaunchMode.externalApplication);
                                        } else {
                                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Could not open proof.")));
                                        }
                                        return;
                                      }

                                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Proof not available.")));
                                    },
                                    icon: Icon(Icons.remove_red_eye),
                                    label: Text("View Proof"),
                                    style: ElevatedButton.styleFrom(backgroundColor: Colors.blue),
                                  ),
                                  const SizedBox(width: 10),
                                  IconButton(
                                    onPressed: () async {
                                      // Download / open externally: prefer DB endpoint -> proof_path; if only base64 and it's image, open same preview; else show message

                                      // Try DB endpoint first
                                      try {
                                        final uriDb = Uri.parse(proofDbUrl); // << CHANGED
                                        if (await canLaunchUrl(uriDb)) {
                                          await launchUrl(uriDb, mode: LaunchMode.externalApplication);
                                          return;
                                        }
                                      } catch (e) {}

                                      if (hasProofPath) {
                                        final uri = Uri.parse(proofUrl!);
                                        if (await canLaunchUrl(uri)) {
                                          await launchUrl(uri, mode: LaunchMode.externalApplication);
                                          return;
                                        } else {
                                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Could not open proof.")));
                                          return;
                                        }
                                      }

                                      if (hasProofBase64) {
                                        try {
                                          final bytes = base64Decode(proofBase64);
                                          final isImg = _isImageBytes(bytes);
                                          if (isImg) {
                                            // show same image preview
                                            showDialog(
                                              context: context,
                                              builder: (_) => Dialog(
                                                child: Column(
                                                  mainAxisSize: MainAxisSize.min,
                                                  children: [
                                                    Padding(
                                                      padding: const EdgeInsets.all(8.0),
                                                      child: Text("Proof - ${app['name']}", style: TextStyle(fontWeight: FontWeight.bold)),
                                                    ),
                                                    Container(
                                                      constraints: BoxConstraints(maxHeight: 400, maxWidth: 400),
                                                      child: Image.memory(bytes),
                                                    ),
                                                    TextButton(onPressed: () => Navigator.pop(context), child: Text("Close")),
                                                  ],
                                                ),
                                              ),
                                            );
                                            return;
                                          } else {
                                            // open PDF inline via temp file (option B)
                                            await _openPdfFromBytes(bytes, (app['proof_filename'] ?? 'proof.pdf'));
                                            return;
                                          }
                                        } catch (e) {
                                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Could not open proof.")));
                                          return;
                                        }
                                      }

                                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Proof not available.")));
                                    },
                                    icon: Icon(Icons.download_outlined),
                                    tooltip: "Open/Download proof",
                                  ),
                                ],
                              ),
                              SizedBox(height: 8),
                            ],

                            // Approve/Decline buttons row
                            Row(
                              children: [
                                Expanded(
                                  child: ElevatedButton.icon(
                                    onPressed: () => updateStatus(
                                        app['email'],
                                        app['appliedAt'],
                                        "Approved"),
                                    icon: Icon(Icons.check),
                                    label: Text("Approve"),
                                    style: ElevatedButton.styleFrom(
                                        backgroundColor: Colors.green),
                                  ),
                                ),
                                SizedBox(width: 10),
                                Expanded(
                                  child: ElevatedButton.icon(
                                    onPressed: () => updateStatus(
                                        app['email'],
                                        app['appliedAt'],
                                        "Declined"),
                                    icon: Icon(Icons.close),
                                    label: Text("Decline"),
                                    style: ElevatedButton.styleFrom(
                                        backgroundColor: Colors.red),
                                  ),
                                ),
                              ],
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
