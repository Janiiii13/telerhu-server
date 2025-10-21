// lib/services/api_service.dart
import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

class ApiService {
  // <-- set to your deployed token-server URL (HTTPS for production)
  static const String _baseUrl =
      '<YOUR_BASE_URL>'; // e.g. https://telerhu-token-server.onrender.com

  /// Returns a non-null Firebase ID token or throws an exception if unavailable.
  static Future<String> _idToken() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw Exception('Not signed in (no Firebase user).');
    }

    // getIdToken() may return a nullable String in some SDK versions.
    final String? token = await user.getIdToken();
    if (token == null || token.isEmpty) {
      throw Exception('Failed to obtain ID token.');
    }
    return token;
  }

  static Future<Map<String, dynamic>> initiateCall(String doctorUid) async {
    final idToken = await _idToken();
    final uri = Uri.parse('$_baseUrl/call/initiate');
    final resp = await http.post(
      uri,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $idToken',
      },
      body: jsonEncode({'doctorUid': doctorUid}),
    );

    if (resp.statusCode >= 200 && resp.statusCode < 300) {
      return jsonDecode(resp.body) as Map<String, dynamic>;
    } else {
      throw Exception('Initiate failed (${resp.statusCode}): ${resp.body}');
    }
  }

  static Future<Map<String, dynamic>> acceptCall(String roomId) async {
    final idToken = await _idToken();
    final uri = Uri.parse('$_baseUrl/call/accept');
    final resp = await http.post(
      uri,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $idToken',
      },
      body: jsonEncode({'roomId': roomId}),
    );

    if (resp.statusCode >= 200 && resp.statusCode < 300) {
      return jsonDecode(resp.body) as Map<String, dynamic>;
    } else {
      throw Exception('Accept failed (${resp.statusCode}): ${resp.body}');
    }
  }

  static Future<void> rejectCall(String roomId) async {
    final idToken = await _idToken();
    final uri = Uri.parse('$_baseUrl/call/reject');
    final resp = await http.post(
      uri,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $idToken',
      },
      body: jsonEncode({'roomId': roomId}),
    );

    if (resp.statusCode >= 200 && resp.statusCode < 300) {
      return;
    } else {
      throw Exception('Reject failed (${resp.statusCode}): ${resp.body}');
    }
  }
}
