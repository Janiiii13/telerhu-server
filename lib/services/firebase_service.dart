// lib/services/firebase_service.dart
import 'dart:async';
import 'package:firebase_database/firebase_database.dart';

class FirebaseService {
  static final DatabaseReference _dbRoot = FirebaseDatabase.instance.ref();

  /// Returns a reference to calls/{roomId}
  static DatabaseReference callRef(String roomId) =>
      _dbRoot.child('calls/$roomId');

  /// Listen to a call node updates (stream of DatabaseEvent)
  static Stream<DatabaseEvent> listenCall(String roomId) {
    return callRef(roomId).onValue;
  }

  /// Read the call node once and return the DataSnapshot (not DatabaseEvent).
  /// This keeps the old contract: Future<DataSnapshot>.
  static Future<DataSnapshot> getCallOnce(String roomId) async {
    final DatabaseEvent event = await callRef(roomId).once();
    return event.snapshot;
  }

  /// Write an incoming pointer under users/{doctorUid}/incomingCalls/{roomId}
  static Future<void> writeIncomingPointerForDoctor(
    String doctorUid,
    String roomId,
    Map<String, dynamic> payload,
  ) {
    return _dbRoot.child('users/$doctorUid/incomingCalls/$roomId').set(payload);
  }

  /// Remove an incoming pointer
  static Future<void> removeIncomingPointer(String doctorUid, String roomId) {
    return _dbRoot.child('users/$doctorUid/incomingCalls/$roomId').remove();
  }
}
