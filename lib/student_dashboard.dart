import 'package:flutter/material.dart';
import 'profile_page.dart';
import 'leave_application_page.dart';
import 'forum_page.dart';
import 'chatbot_page.dart';
import 'time_table_page.dart';
import 'queue_page.dart';
//import 'messages_page.dart';  ///gamil page  remve copmment when the page is done

import 'student_event_page.dart';



class StudentDashboard extends StatefulWidget {
  final String name, email, course, section;

  const StudentDashboard({
    Key? key,
    required this.name,
    required this.email,
    required this.course,
    required this.section,
  }) : super(key: key);

  @override
  _StudentDashboardState createState() => _StudentDashboardState();
}

class _StudentDashboardState extends State<StudentDashboard> {
  int _selectedIndex = 0;
  late final List<Widget> _pages;

  @override
  void initState() {
    super.initState();
    _pages = [
      _buildHomePage(),  // Home
      ProfilePage(       // ✅ Profile tab
        name: widget.name,
        email: widget.email,
        course: widget.course,
        section: widget.section,
      ),
     // MessagesPage(),
    ];
  }

  // This is the redesigned Home Page content
  Widget _buildHomePage() {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 20.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Greeting Section
          Text(
            "Hello, ${widget.name} 👋",
            style: TextStyle(
              fontSize: 32,
              fontWeight: FontWeight.bold,
              color: Colors.grey.shade800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            "Welcome to Student Orbit",
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w500,
              color: Colors.grey.shade800,
            ),
          ),
          Text(
            "How can we help you?",
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w500,
              color: Colors.grey.shade800,
            ),
          ),
          const SizedBox(height: 24),

          // Quick Action Grid
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 16,
            mainAxisSpacing: 16,
            children: [
              _buildDashboardCard(Icons.event_note_outlined, "Events", onTap: () {
  Navigator.push(
    context,
    MaterialPageRoute(
      builder: (context) => StudentEventPage(
        studentName: widget.name,
        studentEmail: widget.email,
      ),
    ),
  );
}),

              _buildDashboardCard(Icons.assignment_turned_in_outlined, "Leave Application", onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => LeaveApplicationPage(
                      name: widget.name,
                      email: widget.email,
                      course: widget.course,
                      section: widget.section,
                    ),
                  ),
                );
              }),
              _buildDashboardCard(
                  Icons.forum_outlined,
                  "Student Forum",
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => ForumPage(
                          userName: widget.name,
                          userEmail: widget.email,
                        ),
                      ),
                    );
                  },
                ),
             _buildDashboardCard(
  Icons.support_agent_outlined,
  "Support Chatbot",
  onTap: () {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ChatbotPage(
          userName: widget.name,
          userEmail: widget.email,
        ),
      ),
    );
  },
),

_buildDashboardCard(
  Icons.schedule,
  "Time Table",
  onTap: () {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => TimeTablePage(
          course: widget.course,
          section: widget.section,
        ),
      ),
    );
  },
),

              _buildDashboardCard(
  Icons.confirmation_number_outlined,
  "Queue System",
  onTap: () {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => QueuePage(
          name: widget.name,
          email: widget.email,
        ),
      ),
    );
  },
),

            ],
          ),
        ],
      ),
    );
  }

  // This is the redesigned Dashboard Card
  Widget _buildDashboardCard(IconData icon, String title, {VoidCallback? onTap}) {
    return GestureDetector(
      onTap: onTap ?? () {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Opening $title...")),
        );
      },
      child: Card(
        elevation: 2,
        shadowColor: Colors.black.withOpacity(0.1),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Container(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 40, color: Color(0xFF5A7BFF)),
              const SizedBox(height: 12),
              Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: Colors.grey.shade700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.of(context).size;

    return Scaffold(
      body: Stack(
        children: [
          Container(color: Colors.white),
          Positioned(
            top: -screenSize.width * 0.3,
            left: -screenSize.width * 0.4,
            child: Container(
              width: screenSize.width,
              height: screenSize.width,
              decoration: BoxDecoration(
                color: Colors.blue.shade100.withOpacity(0.5),
                shape: BoxShape.circle,
              ),
            ),
          ),
          Positioned(
            bottom: -screenSize.width * 0.5,
            right: -screenSize.width * 0.6,
            child: Container(
              width: screenSize.width * 1.2,
              height: screenSize.width * 1.2,
              decoration: BoxDecoration(
                color: Color(0xFFE0C3FC).withOpacity(0.4),
                shape: BoxShape.circle,
              ),
            ),
          ),
          
          SafeArea(
            child: _pages[_selectedIndex],
          ),
        ],
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        onTap: (index) => setState(() => _selectedIndex = index),
        selectedItemColor: Color(0xFF5A7BFF),
        unselectedItemColor: Colors.grey.shade400,
        backgroundColor: Colors.white,
        elevation: 10,
        type: BottomNavigationBarType.fixed,
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.dashboard_outlined),
            activeIcon: Icon(Icons.dashboard),
            label: "Home",
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person_outline),
            activeIcon: Icon(Icons.person),
            label: "Profile",
          ),

        ],
      ),
    );
  }
}
