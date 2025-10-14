import 'package:flutter/material.dart';

class VideoCallPage extends StatelessWidget {
  final String name;
  final String age;
  final String sex;
  final String symptoms;
  final String address;

  const VideoCallPage({
    super.key,
    required this.name,
    required this.age,
    required this.sex,
    required this.symptoms,
    required this.address,
  });

  String _getAlertLevel() {
    final int parsedAge = int.tryParse(age) ?? 0;
    if (symptoms.toLowerCase().contains('chest pain') || parsedAge >= 65) {
      return 'red';
    } else if (symptoms.toLowerCase().contains('fever') || parsedAge >= 50) {
      return 'yellow';
    } else {
      return 'green';
    }
  }

  Color _getAlertColor(String level) {
    switch (level) {
      case 'red':
        return Colors.red;
      case 'yellow':
        return Colors.orange;
      default:
        return Colors.green;
    }
  }

  String _getAlertText(String level) {
    switch (level) {
      case 'red':
        return 'High Risk';
      case 'yellow':
        return 'Moderate Risk';
      default:
        return 'Low Risk';
    }
  }

  Widget _buildVideoArea(BuildContext context) {
    return Container(
      height: 300,
      color: Colors.black,
      child: Stack(
        children: [
          Center(child: Icon(Icons.videocam, color: Colors.white54, size: 100)),
          Positioned(
            bottom: 20,
            left: 0,
            right: 0,
            child: Center(
              child: ElevatedButton.icon(
                onPressed: () => Navigator.pop(context),
                label: Text('End Call'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red,
                  foregroundColor: Colors.white,
                  padding: EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoPanel(
    Color alertColor,
    String alertText,
    BuildContext context,
  ) {
    return Container(
      padding: EdgeInsets.all(16),
      color: Colors.grey[100],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Patient Info',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Colors.green[800],
            ),
          ),
          SizedBox(height: 10),
          Text("👤 Name: $name"),
          Text("🎂 Age: $age"),
          Text("⚧ Sex: $sex"),
          Text("🩺 Symptoms: $symptoms"),
          Text("🏡 Address: $address"),
          SizedBox(height: 20),
          Row(
            children: [
              Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  color: alertColor,
                  shape: BoxShape.circle,
                ),
              ),
              SizedBox(width: 8),
              Text(
                'Alert Level: $alertText',
                style: TextStyle(color: alertColor),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final alertLevel = _getAlertLevel();
    final alertColor = _getAlertColor(alertLevel);
    final alertText = _getAlertText(alertLevel);

    final isWide = MediaQuery.of(context).size.width >= 600;

    return Scaffold(
      appBar: AppBar(
        title: Text('Video Call Interface'),
        backgroundColor: Colors.green[700],
        foregroundColor: Colors.white,
      ),
      body:
          isWide
              ? Row(
                children: [
                  Expanded(child: _buildVideoArea(context)),
                  Expanded(
                    child: _buildInfoPanel(alertColor, alertText, context),
                  ),
                ],
              )
              : SingleChildScrollView(
                child: Column(
                  children: [
                    _buildVideoArea(context),
                    _buildInfoPanel(alertColor, alertText, context),
                  ],
                ),
              ),
    );
  }
}
