import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'config.dart'; // ✅ your baseUrl file

class QueuePage extends StatefulWidget {
  final String name;
  final String email;

  const QueuePage({super.key, required this.name, required this.email});

  @override
  State<QueuePage> createState() => _QueuePageState();
}

class _QueuePageState extends State<QueuePage> {
  String? selectedQueue;
  List<String> availableQueues = [];
  String? tokenNo;
  String? position;
  bool loading = false;

  @override
  void initState() {
    super.initState();
    fetchQueues();
  }

  // ✅ Fetch queues from backend
  Future<void> fetchQueues() async {
    try {
      final response = await http.get(Uri.parse(AppConfig.endpoint("/get_queues")));
      final data = jsonDecode(response.body);

      if (data["status"] == "success") {
        setState(() {
          availableQueues = List<String>.from(data["queues"]);
          if (availableQueues.isNotEmpty) {
            selectedQueue = availableQueues.first;
          }
        });
      }
    } catch (e) {
      print("Error fetching queues: $e");
    }
  }

  // ✅ Join Queue
  Future<void> joinQueue() async {
    if (selectedQueue == null) return;

    setState(() => loading = true);

    final response = await http.post(
      Uri.parse(AppConfig.endpoint("/join_queue")),
      headers: {"Content-Type": "application/json"},
      body: jsonEncode({
        "queue_name": selectedQueue,
        "email": widget.email,
        "name": widget.name,
      }),
    );

    final data = jsonDecode(response.body);
    setState(() => loading = false);

    if (data["status"] == "success") {
      setState(() {
        tokenNo = data["token_no"].toString();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Joined $selectedQueue! Your token is $tokenNo")),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(data["message"] ?? "Failed to join")),
      );
    }
  }

  // ✅ Get Position
  Future<void> getPosition() async {
    if (selectedQueue == null) return;

    setState(() => loading = true);

    final response = await http.post(
      Uri.parse(AppConfig.endpoint("/get_position")),
      headers: {"Content-Type": "application/json"},
      body: jsonEncode({
        "queue_name": selectedQueue,
        "email": widget.email,
      }),
    );

    final data = jsonDecode(response.body);
    setState(() => loading = false);

    if (data["status"] == "success") {
      setState(() {
        position = data["position"].toString();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("You are at position $position in $selectedQueue")),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(data["message"] ?? "Not found in queue")),
      );
    }
  }

@override
Widget build(BuildContext context) {
  return Scaffold(
    appBar: AppBar(title: const Text("Queue System"), centerTitle: true),
    body: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text("Select your queue:", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),

          // Dropdown
          DropdownButtonFormField<String>(
            value: selectedQueue,
            items: availableQueues
                .map((q) => DropdownMenuItem(
                      value: q,
                      child: Text(q),
                    ))
                .toList(),
            onChanged: (val) {
              setState(() {
                selectedQueue = val;
                tokenNo = null;
                position = null;
              });
            },
            decoration: const InputDecoration(
              labelText: "Queue",
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 20),

          if (selectedQueue != null) ...[
            ElevatedButton.icon(
              onPressed: loading ? null : joinQueue,
              icon: const Icon(Icons.login),
              label: const Text("Join Queue"),
            ),
            const SizedBox(height: 10),

            ElevatedButton.icon(
              onPressed: loading ? null : getPosition,
              icon: const Icon(Icons.search),
              label: const Text("Check Position"),
            ),
          ],

          const SizedBox(height: 20),
          if (tokenNo != null)
            Card(
              child: ListTile(
                leading: const Icon(Icons.confirmation_number),
                title: Text("Your Token: $tokenNo"),
              ),
            ),
          if (position != null)
            Card(
              child: ListTile(
                leading: const Icon(Icons.timer),
                title: Text("Your Position: $position"),
              ),
            ),
        ],
      ),
    ),
  );
}
}
