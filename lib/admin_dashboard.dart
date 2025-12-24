import 'package:flutter/material.dart';
import 'login_page.dart';
import 'leave_management_page.dart';
import 'student_management.dart';
import 'AdminTimetablePage.dart';
import 'queue_admin_page.dart';   // <-- NEW IMPORT
import 'admin_event_page.dart';


class AdminDashboard extends StatefulWidget {
  @override
  _AdminDashboardState createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> {
  int _selectedIndex = 0;

  // Pages for Admin Workflow
  final List<Widget> _pages = [
    AdminEventPage(),              

    LeaveApplicationsPage(),
    AdminTimetablePage(),

    // ✅ Queue Admin Page
    QueueAdminPage(),

    StudentManagementPage(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text("Admin Dashboard"),
        actions: [
          IconButton(
            icon: Icon(Icons.logout),
            tooltip: "Logout",
            onPressed: () async {
              final confirm = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: Text("Confirm Logout"),
                  content: Text("Are you sure you want to logout?"),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.of(ctx).pop(false),
                      child: Text("Cancel"),
                    ),
                    ElevatedButton(
                      onPressed: () => Navigator.of(ctx).pop(true),
                      child: Text("Logout"),
                    ),
                  ],
                ),
              );

              if (confirm == true) {
                Navigator.pushAndRemoveUntil(
                  context,
                  MaterialPageRoute(builder: (_) => LoginPage()),
                  (route) => false,
                );
              }
            },
          )
        ],
      ),
      body: _pages[_selectedIndex],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        onTap: (index) => setState(() => _selectedIndex = index),
        type: BottomNavigationBarType.fixed,
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.event), label: "Events"),
          BottomNavigationBarItem(icon: Icon(Icons.assignment), label: "Leave Apps"),
          BottomNavigationBarItem(icon: Icon(Icons.schedule), label: "Timetable"),
          BottomNavigationBarItem(icon: Icon(Icons.confirmation_num), label: "Queue"),
          BottomNavigationBarItem(icon: Icon(Icons.people), label: "Students"),
        ],
      ),
    );
  }
}
