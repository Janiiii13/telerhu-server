import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'firstaid.dart';

class OfflineModePage extends StatelessWidget {
  const OfflineModePage({super.key});

  final List<Map<String, String>> emergencyNumbers = const [
    {"name": "Emergency (911)", "number": "911"},
    {"name": "Ambulance", "number": "12345"},
    {"name": "Local RHU East", "number": "09531908364"},
    {"name": "Local RHU West", "number": "09976508245"},
  ];

  Future<void> _makePhoneCall(String number) async {
    final Uri launchUri = Uri(scheme: 'tel', path: number);
    if (await canLaunchUrl(launchUri)) {
      await launchUrl(launchUri);
    } else {
      throw 'Could not call $number';
    }
  }

  @override
  Widget build(BuildContext context) {
    const Color primaryGreen = Color(0xFF2F8D46);

    return Scaffold(
      backgroundColor: const Color(0xFFB2D8B2),
      appBar: AppBar(
        backgroundColor: primaryGreen,
        title: const Text("Offline Mode"),
        foregroundColor: Colors.white,
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: GridView.count(
          crossAxisCount: 2,
          crossAxisSpacing: 16,
          mainAxisSpacing: 16,
          children: [
            _buildFeatureCard(
              context,
              icon: Icons.health_and_safety,
              title: "First Aid",
              color: Colors.orange,
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const FirstAidPage()),
                );
              },
            ),
            _buildFeatureCard(
              context,
              icon: Icons.phone_in_talk,
              title: "Emergency Hotline",
              color: Colors.red,
              onTap: () {
                showDialog(
                  context: context,
                  builder:
                      (context) => AlertDialog(
                        title: const Text("Emergency Hotline"),
                        content: Column(
                          mainAxisSize: MainAxisSize.min,
                          children:
                              emergencyNumbers.map((e) {
                                return ListTile(
                                  leading: const Icon(
                                    Icons.phone,
                                    color: Colors.red,
                                  ),
                                  title: Text(e["name"]!),
                                  subtitle: Text(e["number"]!),
                                  onTap: () => _makePhoneCall(e["number"]!),
                                );
                              }).toList(),
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(context),
                            child: const Text("Close"),
                          ),
                        ],
                      ),
                );
              },
            ),
            _buildFeatureCard(
              context,
              icon: Icons.map,
              title: "Offline Map",
              color: Colors.blue,
              onTap: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text("Offline Map feature coming soon!"),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFeatureCard(
    BuildContext context, {
    required IconData icon,
    required String title,
    required Color color,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Card(
        color: color,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        elevation: 6,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 50, color: Colors.white),
              const SizedBox(height: 12),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
