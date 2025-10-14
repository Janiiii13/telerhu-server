import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

class FirstAidPage extends StatefulWidget {
  const FirstAidPage({super.key});

  @override
  State<FirstAidPage> createState() => _FirstAidPageState();
}

class _FirstAidPageState extends State<FirstAidPage> {
  final Color primaryGreen = const Color(0xFF2F8D46);

  final List<Map<String, dynamic>> _firstAidGuides = [
    {
      "title": "CPR",
      "steps": [
        "Check responsiveness of the person.",
        "Call emergency hotline immediately.",
        "Place hands in center of chest, push hard and fast (100–120/min).",
        "If trained, give rescue breaths: 30 compressions : 2 breaths.",
        "Continue until help arrives.",
      ],
    },
    {
      "title": "Burns",
      "steps": [
        "Cool burn under running water for at least 10 minutes.",
        "Remove tight clothing/jewelry near burn (not stuck items).",
        "Cover with clean, non-fluffy cloth.",
        "Do NOT apply toothpaste, butter, or oils.",
        "Seek medical help for severe burns.",
      ],
    },
    {
      "title": "Bleeding",
      "steps": [
        "Apply direct pressure on wound with clean cloth.",
        "Elevate injured part if possible.",
        "Keep applying pressure until bleeding stops.",
        "Do NOT remove cloth if soaked—add more layers on top.",
        "Seek medical help if bleeding is severe.",
      ],
    },
    {
      "title": "Choking",
      "steps": [
        "Ask the person if they can cough or speak.",
        "If unable, perform 5 back blows between shoulder blades.",
        "If still choking, do 5 abdominal thrusts (Heimlich maneuver).",
        "Repeat until object is expelled or help arrives.",
      ],
    },
    {
      "title": "Snake Bite",
      "steps": [
        "Keep victim calm and still.",
        "Immobilize affected limb, keep it at or below heart level.",
        "Do NOT suck venom, cut wound, or apply ice.",
        "Call emergency hotline immediately.",
        "Take note of snake appearance if safe.",
      ],
    },
  ];

  Future<void> _makePhoneCall(String number) async {
    final Uri launchUri = Uri(scheme: 'tel', path: number);
    if (await canLaunchUrl(launchUri)) {
      await launchUrl(launchUri);
    } else {
      throw 'Could not call $number';
    }
  }

  Future<void> _shareLocation() async {
    final Uri googleMapsUri = Uri.parse(
      "https://www.google.com/maps/search/nearby+hospital/",
    );
    if (await canLaunchUrl(googleMapsUri)) {
      await launchUrl(googleMapsUri, mode: LaunchMode.externalApplication);
    } else {
      throw 'Could not open Google Maps';
    }
  }

  String _searchQuery = "";

  @override
  Widget build(BuildContext context) {
    final filteredGuides =
        _firstAidGuides
            .where(
              (guide) => guide["title"].toLowerCase().contains(
                _searchQuery.toLowerCase(),
              ),
            )
            .toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text("First Aid"),
        backgroundColor: primaryGreen,
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          // 🚨 Emergency Quick Actions
          Padding(
            padding: const EdgeInsets.all(12.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _emergencyButton(
                  "Call Emergency Hotline",
                  Icons.call,
                  Colors.red,
                  () => _makePhoneCall("911"),
                ),
                _emergencyButton(
                  "Call RHU",
                  Icons.local_hospital,
                  Colors.orange,
                  () => _makePhoneCall("09531908364"),
                ),
                _emergencyButton(
                  "Nearby Hospitals",
                  Icons.location_on,
                  Colors.blue,
                  _shareLocation,
                ),
              ],
            ),
          ),

          // 🔍 Search Bar
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: TextField(
              decoration: InputDecoration(
                hintText: "Search First Aid Guide...",
                prefixIcon: const Icon(Icons.search),
                filled: true,
                fillColor: Colors.grey.shade200,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
              onChanged: (val) {
                setState(() {
                  _searchQuery = val;
                });
              },
            ),
          ),

          // 📋 First Aid Guides
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: filteredGuides.length,
              itemBuilder: (context, index) {
                final guide = filteredGuides[index];
                return Card(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  elevation: 4,
                  child: ExpansionTile(
                    leading: const Icon(
                      Icons.medical_services,
                      color: Colors.green,
                    ),
                    title: Text(
                      guide["title"],
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                      ),
                    ),
                    children:
                        (guide["steps"] as List<String>)
                            .map(
                              (step) => ListTile(
                                leading: const Icon(
                                  Icons.arrow_right,
                                  color: Colors.grey,
                                ),
                                title: Text(step),
                              ),
                            )
                            .toList(),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _emergencyButton(
    String label,
    IconData icon,
    Color color,
    VoidCallback onTap,
  ) {
    return Column(
      children: [
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(50),
          child: CircleAvatar(
            backgroundColor: color,
            radius: 28,
            child: Icon(icon, color: Colors.white, size: 28),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          label,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}
