import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'main.dart';
import 'health_ai_page.dart';
import 'firstaid.dart';

class PublicUserDashboard extends StatelessWidget {
  final String username;

  const PublicUserDashboard({super.key, required this.username});

  final List<Map<String, String>> emergencyNumbers = const [
    {"name": "Emergency (911)", "number": "911"},
    {"name": "Ambulance", "number": "12345"},
    {"name": "Local RHU east", "number": "09531908364"},
    {"name": "Local RHU west", "number": "09976508245"},
  ];

  Future<void> _makePhoneCall(String number) async {
    final Uri launchUri = Uri(scheme: 'tel', path: number);
    if (await canLaunchUrl(launchUri)) {
      await launchUrl(launchUri);
    } else {
      throw 'Could not call $number';
    }
  }

  // Open Google Maps for Nearby RHU
  Future<void> _openNearbyRHU() async {
    final Uri googleMapsUri = Uri.parse(
      "https://www.google.com/maps/search/RHU+near+me+hospitals/",
    );
    if (await canLaunchUrl(googleMapsUri)) {
      await launchUrl(googleMapsUri, mode: LaunchMode.externalApplication);
    } else {
      throw 'Could not open Google Maps';
    }
  }

  // Logout confirmation
  void _showLogoutDialog(BuildContext context) {
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text("Logout"),
            content: const Text("Are you sure you want to logout?"),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context), // close dialog
                child: const Text("No"),
              ),
              TextButton(
                onPressed: () {
                  Navigator.pushAndRemoveUntil(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const SmartRHUApp(),
                    ),
                    (route) => false,
                  );
                },
                child: const Text("Yes"),
              ),
            ],
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Color primaryGreen = const Color(0xFF2F8D46);

    return Scaffold(
      appBar: AppBar(
        title: Text("Welcome, $username 👋"),
        backgroundColor: primaryGreen,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.logout, color: Colors.white),
            tooltip: "Logout",
            onPressed: () => _showLogoutDialog(context),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 20),
            Expanded(
              child: GridView.count(
                crossAxisCount: 2,
                crossAxisSpacing: 16,
                mainAxisSpacing: 16,
                children: [
                  _buildFeatureCard(
                    context,
                    icon: Icons.health_and_safety,
                    title: "Health AI",
                    color: Colors.blue,
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const HealthAIPage(),
                        ),
                      );
                    },
                  ),

                  _buildFeatureCard(
                    context,
                    icon: Icons.health_and_safety,
                    title: "First Aid",
                    color: Colors.orange,
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const FirstAidPage(),
                        ),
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
                                        onTap:
                                            () => _makePhoneCall(e["number"]!),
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
                    icon: Icons.location_on,
                    title: "Nearby RHU",
                    color: Colors.purple,
                    onTap: _openNearbyRHU,
                  ),
                ],
              ),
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
        color: color.withValues(),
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
