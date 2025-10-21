// lib/chat_service.dart
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';

const String kDatabaseUrl =
    "https://telerhu-default-rtdb.asia-southeast1.firebasedatabase.app";

class ChatMessage {
  final String id;
  final String
  from; // sender id (could be rhu_admin, patientId, doctor username)
  final String to; // recipient id (doctor or patient)
  final String text;
  final bool isImage;
  final DateTime timestamp;
  final String senderType; // 'patient' | 'doctor' | 'rhu' | 'unknown'
  final String patientId; // patient id (submission id)
  final String originalFrom; // optional: original patient display/name
  final String? viaRhu; // optional: rhu id if message is sent via RHU

  ChatMessage({
    required this.id,
    required this.from,
    required this.to,
    required this.text,
    required this.isImage,
    DateTime? timestamp,
    this.senderType = 'unknown',
    this.patientId = '',
    this.originalFrom = '',
    this.viaRhu,
  }) : timestamp = timestamp ?? DateTime.now();

  Map<String, dynamic> toMap() => {
    'from': from,
    'to': to,
    'text': text,
    'isImage': isImage,
    'timestamp': timestamp.toIso8601String(),
    'senderType': senderType,
    'patientId': patientId,
    'originalFrom': originalFrom,
    'viaRhu': viaRhu ?? '',
  };

  static ChatMessage fromSnapshot(DataSnapshot snap) {
    final value = snap.value;
    if (value == null || value is! Map) {
      throw Exception('Invalid message snapshot for key ${snap.key}');
    }
    final map = Map<String, dynamic>.from(value);
    final tsStr = (map['timestamp'] ?? '') as String;
    DateTime parsedTs = DateTime.now();
    try {
      if (tsStr.isNotEmpty)
        parsedTs = DateTime.tryParse(tsStr) ?? DateTime.now();
    } catch (_) {
      parsedTs = DateTime.now();
    }

    return ChatMessage(
      id: snap.key ?? '',
      from: (map['from'] ?? '') as String,
      to: (map['to'] ?? '') as String,
      text: (map['text'] ?? '') as String,
      isImage: (map['isImage'] ?? false) as bool,
      timestamp: parsedTs,
      senderType: (map['senderType'] ?? 'unknown') as String,
      patientId: (map['patientId'] ?? '') as String,
      originalFrom: (map['originalFrom'] ?? '') as String,
      viaRhu: (map['viaRhu'] ?? '') == '' ? null : map['viaRhu'] as String?,
    );
  }
}

class ChatService {
  ChatService._private();
  static final ChatService instance = ChatService._private();

  final FirebaseDatabase _db = FirebaseDatabase.instanceFor(
    app: Firebase.app(),
    databaseURL: kDatabaseUrl,
  );

  final Map<String, List<ChatMessage>> _cache = {};
  final Map<String, StreamController<List<ChatMessage>>> _controllers = {};
  final Map<String, StreamSubscription<DatabaseEvent>> _subscriptions = {};
  // Maintain access order for LRU eviction: most-recently-used appended at end
  final List<String> _lru = [];
  // Maximum number of active chat listeners/controllers to keep
  static const int _kMaxActiveChats = 40;

  /// symmetric chat id generator (sorts the two ids to get deterministic id)
  String chatIdFor(String a, String b) {
    final parts = [a.trim(), b.trim()]..sort();
    return '${parts[0]}::${parts[1]}';
  }

  DatabaseReference _messagesRef(String chatId) =>
      _db.ref().child('chats').child(chatId).child('messages');
  DatabaseReference _unreadRef(String chatId) =>
      _db.ref().child('unread').child(chatId);

  void _ensureChat(String chatId) {
    if (_cache.containsKey(chatId)) {
      // bump in LRU
      _lru.remove(chatId);
      _lru.add(chatId);
      return;
    }
    _cache[chatId] = [];

    // Evict least-recently-used if we're above the limit
    try {
      while (_lru.length >= _kMaxActiveChats) {
        final evict = _lru.first;
        _lru.removeAt(0);
        final sub = _subscriptions.remove(evict);
        try {
          sub?.cancel();
        } catch (_) {}
        final ctrl = _controllers.remove(evict);
        try {
          ctrl?.close();
        } catch (_) {}
        _cache.remove(evict);
      }
    } catch (e) {
      debugPrint('ChatService: LRU eviction error: $e');
    }

    final controller = _controllers.putIfAbsent(
      chatId,
      () => StreamController<List<ChatMessage>>.broadcast(),
    );

    // mark as recently used
    _lru.remove(chatId);
    _lru.add(chatId);

    // Emit current cache immediately (possibly empty) so listeners receive an
    // initial event right away. This makes `messagesStream(...).first` return
    // quickly and ensures UIs can show cached messages instantly.
    try {
      if (!controller.isClosed) {
        debugPrint(
          'ChatService: emitting initial cache for $chatId count=${_cache[chatId]!.length}',
        );
        controller.add(List.unmodifiable(_cache[chatId]!));
      }
    } catch (e) {
      debugPrint('ChatService: failed to emit initial cache for $chatId: $e');
    }

    // Load existing messages from the DB and emit when ready
    _loadExistingMessages(chatId);

    try {
      final sub = _messagesRef(chatId)
          .orderByChild('timestamp')
          .onChildAdded
          .listen(
            (event) {
              try {
                final msg = ChatMessage.fromSnapshot(event.snapshot);
                final list = _cache.putIfAbsent(chatId, () => []);
                if (!list.any((m) => m.id == msg.id)) {
                  list.add(msg);
                  list.sort((a, b) => a.timestamp.compareTo(b.timestamp));
                  final controller = _controllers[chatId]!;
                  if (!controller.isClosed) {
                    debugPrint(
                      'ChatService: emitting post-load cache for $chatId count=${list.length}',
                    );
                    controller.add(List.unmodifiable(list));
                  }
                }
              } catch (e) {
                debugPrint('ChatService: failed to parse childAdded: $e');
              }
            },
            onError: (err) {
              debugPrint('ChatService: onChildAdded error for $chatId: $err');
            },
          );

      _subscriptions[chatId] = sub;
    } catch (e) {
      debugPrint('ChatService: failed to attach listener for $chatId: $e');
    }
  }

  Future<void> _loadExistingMessages(String chatId) async {
    try {
      final snap = await _messagesRef(chatId).orderByChild('timestamp').get();
      if (snap.exists && snap.value is Map) {
        final raw = Map<dynamic, dynamic>.from(snap.value as Map);
        final list = _cache.putIfAbsent(chatId, () => []);
        for (final entry in raw.entries) {
          try {
            if (entry.value is Map) {
              final map = Map<String, dynamic>.from(entry.value as Map);
              final tsStr = (map['timestamp'] ?? '') as String;
              DateTime parsedTs = DateTime.now();
              try {
                if (tsStr.isNotEmpty)
                  parsedTs = DateTime.tryParse(tsStr) ?? DateTime.now();
              } catch (_) {
                parsedTs = DateTime.now();
              }
              final msg = ChatMessage(
                id: entry.key,
                from: (map['from'] ?? '') as String,
                to: (map['to'] ?? '') as String,
                text: (map['text'] ?? '') as String,
                isImage: (map['isImage'] ?? false) as bool,
                timestamp: parsedTs,
                senderType: (map['senderType'] ?? 'unknown') as String,
                patientId: (map['patientId'] ?? '') as String,
                originalFrom: (map['originalFrom'] ?? '') as String,
                viaRhu:
                    (map['viaRhu'] ?? '') == ''
                        ? null
                        : map['viaRhu'] as String?,
              );
              if (!list.any((m) => m.id == msg.id)) {
                list.add(msg);
              }
            }
          } catch (e) {
            debugPrint('ChatService: failed to parse existing message: $e');
          }
        }
        list.sort((a, b) => a.timestamp.compareTo(b.timestamp));
        final controller = _controllers[chatId];
        if (controller != null && !controller.isClosed) {
          controller.add(List.unmodifiable(list));
        }
      }
    } catch (e) {
      debugPrint(
        'ChatService: failed to load existing messages for $chatId: $e',
      );
    }
    // Ensure we emit at least an empty list after attempting to load existing
    // messages so callers awaiting `messagesStream(...).first` always receive
    // a value even when there are no messages yet.
    try {
      final controller = _controllers[chatId]!;
      if (!controller.isClosed) {
        debugPrint(
          'ChatService: emitting post-load (final) cache for $chatId count=${_cache[chatId]!.length}',
        );
        controller.add(List.unmodifiable(_cache[chatId]!));
      }
    } catch (e) {
      debugPrint('ChatService: failed to emit post-load cache for $chatId: $e');
    }
  }

  List<ChatMessage> getMessages(String a, String b) {
    final chatId = chatIdFor(a, b);
    _ensureChat(chatId);
    return List.unmodifiable(_cache[chatId]!);
  }

  Stream<List<ChatMessage>> messagesStream(String a, String b) {
    final chatId = chatIdFor(a, b);
    _ensureChat(chatId);
    final controller = _controllers[chatId]!;

    // Return a broadcast stream that emits the current cached messages to each
    // new listener immediately, then forwards subsequent updates from the
    // internal broadcast controller.
    return Stream<List<ChatMessage>>.multi((multi) {
      // Emit current cache immediately for this listener
      try {
        multi.add(List.unmodifiable(_cache[chatId]!));
      } catch (_) {}

      // Forward future events from the internal controller
      final sub = controller.stream.listen(
        (event) {
          if (!multi.isClosed) multi.add(event);
        },
        onError: (e, s) {
          if (!multi.isClosed) multi.addError(e, s);
        },
        onDone: () {
          if (!multi.isClosed) multi.close();
        },
      );

      multi.onCancel = () async {
        await sub.cancel();
      };
    }, isBroadcast: true);
  }

  /// Add a chat message and update inbox rows for doctor/patient.
  ///
  /// Parameters:
  /// - from: sender id (could be rhu_admin or patientId or doctor username)
  /// - to: recipient id (doctor username or patientId)
  /// - text
  /// - senderType: 'patient' | 'doctor' | 'rhu' | 'unknown'
  /// - patientId: strongly recommended when message relates to a patient submission (submission id)
  /// - originalFrom: optional human-friendly patient name (used when RHU posts on behalf of patient)
  /// - viaRhu: optional RHU id if message is sent via RHU
  Future<void> addMessage({
    required String from,
    required String to,
    required String text,
    String senderType = 'unknown',
    String patientId = '',
    String originalFrom = '',
    String? viaRhu,
    bool isImage = false,
  }) async {
    // Attempt to resolve patientId when missing and the message relates to a patient
    if (patientId.isEmpty) {
      try {
        if (senderType == 'patient') {
          // 'from' may be a generated patient id
          final resolved = await _resolveToPatientId(from);
          if (resolved.isNotEmpty) patientId = resolved;
        } else if (senderType == 'doctor') {
          // doctor sending to patient: 'to' might be the patient id
          final resolved = await _resolveToPatientId(to);
          if (resolved.isNotEmpty) patientId = resolved;
        } else {
          // fallback try both
          final r1 = await _resolveToPatientId(from);
          if (r1.isNotEmpty)
            patientId = r1;
          else {
            final r2 = await _resolveToPatientId(to);
            if (r2.isNotEmpty) patientId = r2;
          }
        }
      } catch (e) {
        debugPrint('addMessage: failed to resolve patientId: $e');
      }
    }
    final chatId = chatIdFor(from, to);
    _ensureChat(chatId);

    debugPrint(
      '[ChatService] addMessage chatId=$chatId from=$from to=$to senderType=$senderType patientId=$patientId originalFrom=$originalFrom viaRhu=$viaRhu isImage=$isImage text="$text"',
    );

    final ref = _messagesRef(chatId).push();
    final map = {
      'from': from,
      'to': to,
      'text': text,
      'isImage': isImage,
      'timestamp': DateTime.now().toIso8601String(),
      'senderType': senderType,
      'patientId': patientId,
      'originalFrom': originalFrom,
      'viaRhu': viaRhu ?? '',
    };

    await ref.set(map);

    // increment unread counter (best-effort)
    try {
      await _unreadRef(chatId).runTransaction((current) {
        int cur = 0;
        if (current != null) {
          if (current is int)
            cur = current;
          else
            cur = int.tryParse(current.toString()) ?? 0;
        }
        return Transaction.success(cur + 1);
      });
    } catch (e) {
      debugPrint('ChatService: failed to increment unread $e');
    }

    // Update inbox indices for efficient listing.
    try {
      if (senderType == 'patient' || patientId.isNotEmpty) {
        final pid = patientId.isNotEmpty ? patientId : from;
        final pNameFallback = await _fetchPatientName(pid);

        final doctorId = to;
        if (doctorId.isNotEmpty) {
          final doctorName = await _fetchDoctorName(doctorId);
          final inboxData = {
            'conversationId': chatId,
            'patientId': pid,
            'patientName': pNameFallback,
            'lastMessage': text,
            'timestamp': DateTime.now().toIso8601String(),
          };
          await _db
              .ref()
              .child('doctor_inboxes')
              .child(doctorId)
              .child(chatId)
              .set(inboxData);

          final pInboxData = {
            'conversationId': chatId,
            'doctorId': doctorId,
            'doctorName': doctorName,
            'lastMessage': text,
            'timestamp': DateTime.now().toIso8601String(),
          };
          await _db
              .ref()
              .child('patient_inboxes')
              .child(pid)
              .child(chatId)
              .set(pInboxData);
        } else {
          final pInboxData = {
            'conversationId': chatId,
            'doctorId': '',
            'doctorName': '',
            'lastMessage': text,
            'timestamp': DateTime.now().toIso8601String(),
          };
          await _db
              .ref()
              .child('patient_inboxes')
              .child(pid)
              .child(chatId)
              .set(pInboxData);
        }
      } else if (senderType == 'doctor') {
        final doctorId = from;
        final pid = patientId.isNotEmpty ? patientId : to;
        if (pid.isNotEmpty) {
          final doctorName = await _fetchDoctorName(doctorId);
          final patientName =
              originalFrom.isNotEmpty
                  ? originalFrom
                  : await _fetchPatientName(pid);
          final pInboxData = {
            'conversationId': chatId,
            'doctorId': doctorId,
            'doctorName': doctorName,
            'lastMessage': text,
            'timestamp': DateTime.now().toIso8601String(),
          };
          await _db
              .ref()
              .child('patient_inboxes')
              .child(pid)
              .child(chatId)
              .set(pInboxData);

          final dInboxData = {
            'conversationId': chatId,
            'patientId': pid,
            'patientName': patientName,
            'lastMessage': text,
            'timestamp': DateTime.now().toIso8601String(),
          };
          await _db
              .ref()
              .child('doctor_inboxes')
              .child(doctorId)
              .child(chatId)
              .set(dInboxData);
        }
      } else {
        // fallback (e.g., RHU)
        if (patientId.isNotEmpty) {
          final maybeDoc = to;
          if (maybeDoc.isNotEmpty) {
            final patientName = await _fetchPatientName(patientId);
            final doctorName = await _fetchDoctorName(maybeDoc);
            await _db
                .ref()
                .child('doctor_inboxes')
                .child(maybeDoc)
                .child(chatId)
                .set({
                  'conversationId': chatId,
                  'patientId': patientId,
                  'patientName': patientName,
                  'lastMessage': text,
                  'timestamp': DateTime.now().toIso8601String(),
                });
            await _db
                .ref()
                .child('patient_inboxes')
                .child(patientId)
                .child(chatId)
                .set({
                  'conversationId': chatId,
                  'doctorId': maybeDoc,
                  'doctorName': doctorName,
                  'lastMessage': text,
                  'timestamp': DateTime.now().toIso8601String(),
                });
          }
        }
      }
    } catch (e) {
      debugPrint('ChatService: failed to update inbox indices: $e');
    }
  }

  Future<void> markRead(String a, String b) async {
    final chatId = chatIdFor(a, b);
    try {
      await _unreadRef(chatId).set(0);
    } catch (e) {
      debugPrint('ChatService.markRead error: $e');
    }
  }

  Future<void> seedIfEmpty(
    String a,
    String b, {
    required String welcomeFrom,
    required String message,
    String patientId = '',
  }) async {
    final chatId = chatIdFor(a, b);
    final snap = await _messagesRef(chatId).get();
    if (!snap.exists) {
      await addMessage(
        from: welcomeFrom,
        to: (welcomeFrom == a) ? b : a,
        text: message,
        isImage: false,
        senderType: 'doctor',
        patientId: patientId,
        originalFrom: '',
      );
    }
  }

  Future<int> unreadCount(String a, String b) async {
    final chatId = chatIdFor(a, b);
    final snap = await _unreadRef(chatId).get();
    if (!snap.exists) {
      return 0;
    }
    final v = snap.value;
    if (v is int) {
      return v;
    }
    return int.tryParse(v.toString()) ?? 0;
  }

  Future<void> disposeService() async {
    for (final sub in _subscriptions.values) {
      await sub.cancel();
    }
    for (final c in _controllers.values) {
      await c.close();
    }
    _subscriptions.clear();
    _controllers.clear();
    _cache.clear();
  }

  /// Fetch patient display name from /users/{patientId}, saving name from /submissions if not present
  Future<String> _fetchPatientName(String patientId) async {
    if (patientId.isEmpty) return 'Patient';
    try {
      // First, try /users/{patientId}
      final userSnap = await _db.ref().child('users').child(patientId).get();
      if (userSnap.exists && userSnap.value is Map) {
        final map = Map<String, dynamic>.from(userSnap.value as Map);
        final name = (map['name'] ?? map['fullname'] ?? '').toString().trim();
        if (name.isNotEmpty) return name;
        // If name not present, fetch from /submissions and update
        final subSnap =
            await _db.ref().child('submissions').child(patientId).get();
        if (subSnap.exists && subSnap.value is Map) {
          final subMap = Map<String, dynamic>.from(subSnap.value as Map);
          final fullname = (subMap['fullname'] ?? '').toString().trim();
          String newName = fullname;
          if (newName.isEmpty) {
            final fn = (subMap['firstname'] ?? '').toString().trim();
            final ln = (subMap['lastname'] ?? '').toString().trim();
            if (fn.isNotEmpty && ln.isNotEmpty)
              newName = '$fn $ln';
            else if (fn.isNotEmpty)
              newName = fn;
            else if (ln.isNotEmpty)
              newName = ln;
          }
          if (newName.isNotEmpty) {
            // Update existing user with name
            await _db.ref().child('users').child(patientId).update({
              'name': newName,
            });
            return newName;
          }
        }
      } else {
        // If not in /users, fetch from /submissions and create user with name and role
        final subSnap =
            await _db.ref().child('submissions').child(patientId).get();
        if (subSnap.exists && subSnap.value is Map) {
          final map = Map<String, dynamic>.from(subSnap.value as Map);
          final fullname = (map['fullname'] ?? '').toString().trim();
          String name = fullname;
          if (name.isEmpty) {
            final fn = (map['firstname'] ?? '').toString().trim();
            final ln = (map['lastname'] ?? '').toString().trim();
            if (fn.isNotEmpty && ln.isNotEmpty)
              name = '$fn $ln';
            else if (fn.isNotEmpty)
              name = fn;
            else if (ln.isNotEmpty)
              name = ln;
          }
          if (name.isNotEmpty) {
            // Create new user with name and role 'patient'
            await _db.ref().child('users').child(patientId).set({
              'name': name,
              'role': 'patient',
            });
            return name;
          }
        }
      }
    } catch (e) {
      debugPrint('ChatService._fetchPatientName error: $e');
    }
    return 'Patient';
  }

  /// Fetch doctor display name from /users/{doctorId}
  Future<String> _fetchDoctorName(String doctorId) async {
    if (doctorId.isEmpty) return doctorId;
    try {
      final snap = await _db.ref().child('users').child(doctorId).get();
      if (snap.exists && snap.value is Map) {
        final map = Map<String, dynamic>.from(snap.value as Map);
        final name = (map['name'] ?? map['fullname'] ?? '').toString().trim();
        if (name.isNotEmpty) return name;
      }
    } catch (e) {
      debugPrint('ChatService._fetchDoctorName error: $e');
    }
    return doctorId;
  }

  /// Convenience streams used by UIs
  Stream<DatabaseEvent> doctorInboxStream(String doctorId) {
    return _db
        .ref()
        .child('doctor_inboxes')
        .child(doctorId)
        .orderByChild('timestamp')
        .onValue;
  }

  Stream<DatabaseEvent> patientInboxStream(String patientId) {
    return _db
        .ref()
        .child('patient_inboxes')
        .child(patientId)
        .orderByChild('timestamp')
        .onValue;
  }

  /// Stream for the entire patient_inboxes root. Useful for admin/aggregated views.
  Stream<DatabaseEvent> allPatientInboxesStream() {
    return _db.ref().child('patient_inboxes').onValue;
  }

  /// Resolve a provided identifier to a canonical patientId if possible.
  /// Checks /users, /submissions and /patient_inboxes for matches.
  Future<String> _resolveToPatientId(String identifier) async {
    if (identifier.isEmpty) return '';
    try {
      // 1) If /users/{identifier} exists and role indicates patient, return it
      final userSnap = await _db.ref().child('users').child(identifier).get();
      if (userSnap.exists && userSnap.value is Map) {
        final map = Map<String, dynamic>.from(userSnap.value as Map);
        final role = (map['role'] ?? '').toString().toLowerCase();
        if (role == 'patient' || role == 'user') return identifier;
      }

      // 2) If /patient_inboxes/{identifier} exists, return it
      final pSnap =
          await _db.ref().child('patient_inboxes').child(identifier).get();
      if (pSnap.exists) return identifier;

      // 3) If /submissions/{identifier} exists, return it
      final sSnap =
          await _db.ref().child('submissions').child(identifier).get();
      if (sSnap.exists) return identifier;

      // 4) No direct match, return empty
    } catch (e) {
      debugPrint('ChatService._resolveToPatientId error: $e');
    }
    return '';
  }
}
