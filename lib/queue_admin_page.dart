import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'config.dart';

class QueueAdminPage extends StatefulWidget {
  const QueueAdminPage({super.key});

  @override
  State<QueueAdminPage> createState() => _QueueAdminPageState();
}

class _QueueAdminPageState extends State<QueueAdminPage> {
  String? selectedQueue;
  List<String> availableQueues = [];
  Map<String, dynamic>? queueDetails;
  bool loading = false;
  final TextEditingController _newQueueController = TextEditingController();

  @override
  void initState() {
    super.initState();
    fetchQueues();
  }

  // ✅ Fetch all queues
  Future<void> fetchQueues() async {
    try {
      final response = await http.get(Uri.parse(AppConfig.endpoint("/get_queues")));
      final data = jsonDecode(response.body);

      if (data["status"] == "success") {
        setState(() {
          availableQueues = List<String>.from(data["queues"]);
          if (availableQueues.isNotEmpty) {
            if (selectedQueue == null || !availableQueues.contains(selectedQueue)) {
              selectedQueue = availableQueues.first;
              fetchQueueDetails();
            }
          } else {
            selectedQueue = null;
            queueDetails = null;
          }
        });
      }
    } catch (e) {
      print("Error fetching queues: $e");
    }
  }

  // ✅ Create new queue
  Future<void> createQueue() async {
    if (_newQueueController.text.trim().isEmpty) return;

    final response = await http.post(
      Uri.parse(AppConfig.endpoint("/create_queue")),
      headers: {"Content-Type": "application/json"},
      body: jsonEncode({"queue_name": _newQueueController.text.trim()}),
    );

    final data = jsonDecode(response.body);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(data["message"] ?? "Error")),
    );

    if (data["status"] == "success") {
      _newQueueController.clear();
      await fetchQueues();
    }
  }

  // ✅ Fetch queue details
  Future<void> fetchQueueDetails() async {
    if (selectedQueue == null) return;

    setState(() => loading = true);

    try {
      final response = await http.post(
        Uri.parse(AppConfig.endpoint("/get_queue_details")),
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({"queue_name": selectedQueue}),
      );

      final data = jsonDecode(response.body);
      setState(() => loading = false);

      if (data["status"] == "success") {
        setState(() {
          queueDetails = data["queue"];
        });
      } else {
        setState(() {
          queueDetails = null;
        });
      }
    } catch (e) {
      setState(() => loading = false);
      print("Error fetching queue details: $e");
    }
  }

  // ✅ Next token
  Future<void> nextToken() async {
    if (selectedQueue == null) return;

    final response = await http.post(
      Uri.parse(AppConfig.endpoint("/next_token")),
      headers: {"Content-Type": "application/json"},
      body: jsonEncode({"queue_name": selectedQueue}),
    );

    final data = jsonDecode(response.body);
    if (data["status"] == "success") {
      await fetchQueueDetails();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Moved to token ${data['current_token']}")),
      );
    }
  }

  // ✅ Skip token
  Future<void> skipToken() async {
    if (selectedQueue == null) return;

    final response = await http.post(
      Uri.parse(AppConfig.endpoint("/skip_token")),
      headers: {"Content-Type": "application/json"},
      body: jsonEncode({"queue_name": selectedQueue}),
    );

    final data = jsonDecode(response.body);
    if (data["status"] == "success") {
      await fetchQueueDetails();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Skipped to token ${data['current_token']}")),
      );
    }
  }

  // ---------------- New: Delete whole queue ----------------
  Future<void> deleteQueue() async {
    if (selectedQueue == null) return;

    // Confirm
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text("Delete queue"),
        content: Text("Are you sure you want to delete the queue '$selectedQueue'? This cannot be undone."),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text("Cancel")),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text("Delete")),
        ],
      ),
    );

    if (confirm != true) return;

    final response = await http.post(
      Uri.parse(AppConfig.endpoint("/delete_queue")),
      headers: {"Content-Type": "application/json"},
      body: jsonEncode({"queue_name": selectedQueue}),
    );

    final data = jsonDecode(response.body);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(data["message"] ?? "Error")),
    );

    if (data["status"] == "success") {
      // Refresh list
      await fetchQueues();
    }
  }

  // ---------------- New: Delete a single token ----------------
  Future<void> deleteToken(int tokenNo) async {
    if (selectedQueue == null) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text("Delete token"),
        content: Text("Are you sure you want to delete token #$tokenNo from '$selectedQueue'?"),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text("Cancel")),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text("Delete")),
        ],
      ),
    );

    if (confirm != true) return;

    final response = await http.post(
      Uri.parse(AppConfig.endpoint("/delete_token")),
      headers: {"Content-Type": "application/json"},
      body: jsonEncode({"queue_name": selectedQueue, "token_no": tokenNo}),
    );

    final data = jsonDecode(response.body);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(data["message"] ?? "Error")),
    );

    if (data["status"] == "success") {
      await fetchQueueDetails();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Queue Admin")),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ✅ Create new queue
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _newQueueController,
                    decoration: const InputDecoration(
                      labelText: "New Queue Name",
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                ElevatedButton(
                  onPressed: createQueue,
                  child: const Text("Create"),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // ✅ Queue Dropdown
            DropdownButtonFormField<String>(
              value: selectedQueue,
              items: availableQueues
                  .map((q) => DropdownMenuItem(value: q, child: Text(q)))
                  .toList(),
              onChanged: (val) {
                setState(() {
                  selectedQueue = val;
                  fetchQueueDetails();
                });
              },
              decoration: const InputDecoration(
                labelText: "Select Queue",
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 20),

            // ✅ Queue Details
            if (queueDetails != null) ...[
              Text(
                "Current Token: ${queueDetails!['current_token']}",
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 10),

              // Buttons
Wrap(
  spacing: 10,
  runSpacing: 10,
  alignment: WrapAlignment.center,
  children: [
    ElevatedButton.icon(
      onPressed: nextToken,
      icon: const Icon(Icons.arrow_forward),
      label: const Text("Next"),
    ),
    ElevatedButton.icon(
      onPressed: skipToken,
      icon: const Icon(Icons.skip_next),
      label: const Text("Skip"),
    ),
    IconButton(
      icon: const Icon(Icons.refresh),
      onPressed: fetchQueueDetails,
    ),
    ElevatedButton.icon(
      style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
      onPressed: deleteQueue,
      icon: const Icon(Icons.delete_forever),
      label: const Text("Delete Queue"),
    ),
  ],
),

              const SizedBox(height: 20),

              // ✅ Waiting List
              Expanded(
                child: loading
                    ? const Center(child: CircularProgressIndicator())
                    : ListView(
                        children: (queueDetails!["tokens"] as List)
                            .map((t) => Card(
                                  color: t["status"] == "waiting"
                                      ? Colors.white
                                      : t["status"] == "in_progress"
                                          ? Colors.orange.shade100
                                          : Colors.grey.shade300, // done
                                  child: ListTile(
                                    leading: CircleAvatar(
                                      child: Text(t["token_no"].toString()),
                                    ),
                                    title: Text(t["name"]),
                                    subtitle: Text(t["email"]),
                                    // Show status + delete icon
                                    trailing: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          t["status"],
                                          style: TextStyle(
                                            color: t["status"] == "waiting"
                                                ? Colors.green
                                                : t["status"] == "in_progress"
                                                    ? Colors.orange
                                                    : Colors.grey, // done
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        // Delete single token icon
                                        IconButton(
                                          icon: const Icon(Icons.delete),
                                          onPressed: () {
                                            // confirm + delete
                                            deleteToken(t["token_no"]);
                                          },
                                        ),
                                      ],
                                    ),
                                  ),
                                ))
                            .toList(),
                      ),
              ),
            ] else
              const Center(child: Text("Select or create a queue to manage")),
          ],
        ),
      ),
    );
  }
}
