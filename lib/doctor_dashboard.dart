import 'package:flutter/material.dart';
import 'chats.dart';
import 'video_call_page.dart';

class DoctorDashboard extends StatefulWidget {
  final String doctorName;

  const DoctorDashboard({
    super.key,
    required this.doctorName,
    required String username,
  });

  @override
  State<DoctorDashboard> createState() => _DoctorDashboardState();
}

class _DoctorDashboardState extends State<DoctorDashboard>
    with SingleTickerProviderStateMixin {
  final Color primaryGreen = const Color(0xFF2F8D46);
  late TabController _tabController;

  bool hasNotifications = true; // Simulate unread notifications

  final List<String> notifications = [
    'New message from Maria Santos.',
    'Juan Dela Cruz requested a video consultation.',
  ];

  final List<Map<String, String>> patients = [
    {
      'name': 'Maria Santos',
      'age': '32',
      'sex': 'Female',
      'symptoms': 'Fever, cough, body pain',
      'address': '123 Purok 2, Barangay Malusog',
    },
    {
      'name': 'Juan Dela Cruz',
      'age': '45',
      'sex': 'Male',
      'symptoms': 'Chest pain, dizziness',
      'address': '456 Purok 4, Barangay Malusog',
    },
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _showNotifications() {
    setState(() {
      hasNotifications = false;
    });

    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Notifications'),
            content: SizedBox(
              width: double.maxFinite,
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: notifications.length,
                itemBuilder: (context, index) {
                  return ListTile(
                    leading: const Icon(Icons.notifications),
                    title: Text(notifications[index]),
                  );
                },
              ),
            ),
            actions: [
              TextButton(
                child: const Text('Close'),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFB2D8B2),
      appBar: AppBar(
        title: const Text('TeleRHU'),
        backgroundColor: primaryGreen,
        foregroundColor: Colors.white,
        actions: [
          Stack(
            children: [
              IconButton(
                icon: const Icon(Icons.notifications),
                onPressed: _showNotifications,
              ),
              if (hasNotifications)
                Positioned(
                  right: 10,
                  top: 10,
                  child: Container(
                    width: 10,
                    height: 10,
                    decoration: const BoxDecoration(
                      color: Colors.red,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
            ],
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () {
              showDialog(
                context: context,
                builder:
                    (context) => AlertDialog(
                      title: const Text('Logout Confirmation'),
                      content: const Text('Are you sure you want to log out?'),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text('Cancel'),
                        ),
                        TextButton(
                          onPressed: () {
                            Navigator.of(context).pop();
                            Navigator.pushReplacementNamed(context, '/');
                          },
                          child: const Text('Logout'),
                        ),
                      ],
                    ),
              );
            },
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: const [
              BoxShadow(
                color: Colors.black26,
                blurRadius: 15,
                offset: Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            children: [
              Text(
                'Patient Submissions',
                style: TextStyle(
                  fontSize: 24,
                  color: primaryGreen,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 20),
              TabBar(
                controller: _tabController,
                labelColor: primaryGreen,
                indicatorColor: primaryGreen,
                tabs: const [Tab(text: 'Inbox'), Tab(text: 'Video Call')],
              ),
              const SizedBox(height: 10),
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    buildPatientList(isChat: true),
                    buildPatientList(isChat: false),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget buildPatientList({required bool isChat}) {
    return ListView.builder(
      itemCount: patients.length,
      itemBuilder: (context, index) {
        final patient = patients[index];
        return Card(
          elevation: 3,
          margin: const EdgeInsets.symmetric(vertical: 8),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: primaryGreen,
              child: const Icon(Icons.person, color: Colors.white),
            ),
            title: Text(
              patient['name']!,
              style: TextStyle(color: primaryGreen),
            ),
            subtitle: Text(
              'Age: ${patient['age']} • ${patient['sex']}\n${patient['symptoms']}',
            ),
            trailing: ElevatedButton(
              onPressed: () {
                if (isChat) {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder:
                          (_) => ChatPage(
                            sender: widget.doctorName,
                            doctor: patient['name']!,
                            initialMessage: '',
                          ),
                    ),
                  );
                } else {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder:
                          (_) => VideoCallPage(
                            name: patient['name']!,
                            age: patient['age']!,
                            sex: patient['sex']!,
                            symptoms: patient['symptoms']!,
                            address: patient['address']!,
                          ),
                    ),
                  );
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: primaryGreen,
                foregroundColor: Colors.white,
              ),
              child: Text(isChat ? 'Chat' : 'Video Call'),
            ),
          ),
        );
      },
    );
  }
}
