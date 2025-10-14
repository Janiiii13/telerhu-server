import 'package:flutter/material.dart';
import 'chats.dart'; // Make sure chats.dart is in the same folder or adjust the path

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      home: InboxPage(),
      debugShowCheckedModeBanner: false,
    );
  }
}

class InboxPage extends StatefulWidget {
  const InboxPage({super.key});

  @override
  State<InboxPage> createState() => _InboxPageState();
}

class _InboxPageState extends State<InboxPage> {
  final TextEditingController _searchController = TextEditingController();
  final Color primaryGreen = const Color(0xFF2F8D46);

  final List<Map<String, dynamic>> _allMessages = const [
    {'sender': 'Juan Dela Cruz', 'doctor': 'Dr. Ramos'},
    {'sender': 'Anna Lopez', 'doctor': 'Dr. Santos'},
  ];

  List<Map<String, dynamic>> _filteredMessages = [];

  @override
  void initState() {
    super.initState();
    _filteredMessages = List.from(_allMessages);
    _searchController.addListener(_filterMessages);
  }

  void _filterMessages() {
    final query = _searchController.text.toLowerCase();
    setState(() {
      _filteredMessages =
          _allMessages.where((msg) {
            final sender = msg['sender'].toLowerCase();
            final doctor = msg['doctor'].toLowerCase();
            return sender.contains(query) || doctor.contains(query);
          }).toList();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Inbox'),
        backgroundColor: primaryGreen,
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: TextField(
              controller: _searchController,
              decoration: const InputDecoration(
                hintText: 'Search by patient or doctor...',
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(),
              ),
            ),
          ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(8),
              itemCount: _filteredMessages.length,
              itemBuilder: (context, index) {
                final msg = _filteredMessages[index];
                return Card(
                  elevation: 2,
                  margin: const EdgeInsets.symmetric(vertical: 6),
                  child: ListTile(
                    title: Text(msg['sender']),
                    subtitle: Text(msg['doctor']),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder:
                              (context) => ChatPage(
                                sender: msg['sender'],
                                doctor: msg['doctor'],
                                initialMessage: '',
                              ),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
