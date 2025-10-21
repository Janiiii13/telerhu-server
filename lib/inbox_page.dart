// lib/inbox_page.dart
import 'package:flutter/material.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:firebase_core/firebase_core.dart';
import 'chat_service.dart';
import 'chats.dart';
import 'name_lookup.dart';
import 'patient_inbox.dart';
import 'combined_inbox.dart';

const String kDatabaseUrl =
    "https://telerhu-default-rtdb.asia-southeast1.firebasedatabase.app";
// Only prefetch messages for the first N inbox items to limit DB listeners
const int kPrefetchLimit = 20;

class InboxPage extends StatefulWidget {
  final String currentUsername;

  const InboxPage({super.key, required this.currentUsername});

  @override
  State<InboxPage> createState() => _InboxPageState();
}

class _InboxPageState extends State<InboxPage> {
  bool _isDoctor = false;
  bool _isPatient = false;
  bool _roleDetermined = false;
  final Set<String> _prefetchedChats = {};

  @override
  void initState() {
    super.initState();
    _determineRole();
  }

  Future<void> _determineRole() async {
    try {
      final db = FirebaseDatabase.instanceFor(
        app: Firebase.app(),
        databaseURL: kDatabaseUrl,
      );
      final snap =
          await db.ref().child('users').child(widget.currentUsername).get();
      if (snap.exists && snap.value is Map) {
        final map = Map<String, dynamic>.from(snap.value as Map);
        final role = (map['role'] ?? '').toString().toLowerCase();
        setState(() {
          _isDoctor = role == 'doctor';
          _isPatient = role == 'user' || role == 'patient';
          _roleDetermined = true;
        });
      } else {
        // Not a known user in /users — check if has patient_inboxes or doctor_inboxes
        final patientInboxSnap =
            await db
                .ref()
                .child('patient_inboxes')
                .child(widget.currentUsername)
                .get();
        final doctorInboxSnap =
            await db
                .ref()
                .child('doctor_inboxes')
                .child(widget.currentUsername)
                .get();
        setState(() {
          _isPatient = patientInboxSnap.exists;
          _isDoctor =
              doctorInboxSnap.exists && !_isPatient; // prefer patient if both
          _roleDetermined = true;
        });
      }
    } catch (e) {
      debugPrint('Inbox: role determine error: $e');
      setState(() {
        _isDoctor = false;
        _isPatient = false;
        _roleDetermined = true;
      });
    }
  }

  String otherFromChatId(String chatId) {
    final parts = chatId.split('::');
    if (parts.length != 2) return chatId;
    return parts[0] == widget.currentUsername ? parts[1] : parts[0];
  }

  @override
  Widget build(BuildContext context) {
    final Color primaryGreen = const Color(0xFF2F8D46);

    if (!_roleDetermined) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Inbox'),
          backgroundColor: primaryGreen,
        ),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    // If doctor -> use doctor_inboxes stream
    if (_isDoctor) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Inbox'),
          backgroundColor: primaryGreen,
        ),
        body: RefreshIndicator(
          onRefresh: () async {
            // Trigger a rebuild to refresh the stream
            setState(() {});
          },
          child: StreamBuilder<DatabaseEvent>(
            stream: ChatService.instance.doctorInboxStream(
              widget.currentUsername,
            ),
            builder: (context, snap) {
              if (snap.connectionState == ConnectionState.waiting)
                return const Center(child: CircularProgressIndicator());
              if (!snap.hasData || snap.data!.snapshot.value == null)
                return SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  child: SizedBox(
                    height: MediaQuery.of(context).size.height,
                    child: const Center(child: Text('No conversations yet.')),
                  ),
                );
              try {
                final raw = Map<dynamic, dynamic>.from(
                  snap.data!.snapshot.value as Map,
                );
                final items =
                    raw.entries.map((e) {
                      final v = e.value;
                      if (v is Map) {
                        final vMap = Map<dynamic, dynamic>.from(v);
                        final convoId =
                            (vMap['conversationId'] ?? e.key ?? '').toString();
                        final patientId = (vMap['patientId'] ?? '').toString();
                        final patientName =
                            (vMap['patientName'] ?? '').toString();
                        final lastMessage =
                            (vMap['lastMessage'] ?? '').toString();
                        final timestampRaw = vMap['timestamp'];
                        DateTime ts = DateTime.now();
                        try {
                          if (timestampRaw is String)
                            ts =
                                DateTime.tryParse(timestampRaw) ??
                                DateTime.now();
                          if (timestampRaw is int)
                            ts = DateTime.fromMillisecondsSinceEpoch(
                              timestampRaw,
                            );
                        } catch (_) {}

                        // Compute canonical partner id (patient id) so we never use display names as ids
                        String partnerId =
                            patientId.isNotEmpty
                                ? patientId
                                : (() {
                                  if (convoId.contains('::')) {
                                    final parts = convoId.split('::');
                                    if (parts.length == 2) {
                                      return parts[0] == widget.currentUsername
                                          ? parts[1]
                                          : parts[0];
                                    }
                                  }
                                  return patientName;
                                })();

                        return {
                          'conversationId': convoId,
                          'partnerId': partnerId,
                          'display':
                              patientName.isNotEmpty
                                  ? patientName
                                  : (patientId.isNotEmpty
                                      ? patientId
                                      : convoId),
                          'lastMessage': lastMessage,
                          'timestamp': ts,
                        };
                      } else {
                        return {
                          'conversationId': e.key.toString(),
                          'partnerId': e.key.toString(),
                          'display': e.key.toString(),
                          'lastMessage': '',
                          'timestamp': DateTime.now(),
                        };
                      }
                    }).toList();

                items.sort(
                  (a, b) => (b['timestamp'] as DateTime).compareTo(
                    a['timestamp'] as DateTime,
                  ),
                );

                return ListView.separated(
                  padding: const EdgeInsets.all(8),
                  // +1 for the 'All Patients' entry at the top
                  itemCount: items.length + 1,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    if (index == 0) {
                      return ListTile(
                        leading: CircleAvatar(
                          backgroundColor: primaryGreen,
                          child: const Icon(Icons.group, color: Colors.white),
                        ),
                        title: Text(
                          'All Patients',
                          style: TextStyle(
                            color: primaryGreen,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: const Text('View all patient inboxes'),
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const CombinedInboxPage(),
                            ),
                          );
                        },
                      );
                    }

                    final it = items[index - 1];
                    final otherId = it['partnerId'] as String;
                    final lastMessage = it['lastMessage'] as String;
                    final ts = it['timestamp'] as DateTime;
                    // Prefetch messages for this conversation so ChatPage opens instantly
                    // and is already receiving realtime updates. Run in microtask to avoid
                    // doing work during build synchronously.
                    // Prefetch when this tile is built (visible). Track prefetched
                    // conversation ids so we don't repeat work.
                    final convoId = it['conversationId'] as String;
                    if (!_prefetchedChats.contains(convoId)) {
                      _prefetchedChats.add(convoId);
                      Future.microtask(
                        () => ChatService.instance
                            .messagesStream(widget.currentUsername, otherId)
                            .first
                            .timeout(
                              const Duration(seconds: 5),
                              onTimeout: () => <ChatMessage>[],
                            )
                            .catchError((_) => <ChatMessage>[]),
                      );
                    }
                    return FutureBuilder<String>(
                      future: NameLookup.instance.getName(otherId),
                      builder: (context, nameSnap) {
                        final display =
                            (nameSnap.connectionState == ConnectionState.done &&
                                    nameSnap.hasData)
                                ? nameSnap.data!
                                : otherId;

                        return ListTile(
                          leading: CircleAvatar(
                            backgroundColor: primaryGreen,
                            child: const Icon(
                              Icons.person,
                              color: Colors.white,
                            ),
                          ),
                          title: Text(
                            display,
                            style: TextStyle(
                              color: primaryGreen,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          subtitle: Text(
                            lastMessage.isNotEmpty
                                ? lastMessage
                                : 'No messages yet',
                          ),
                          trailing: FutureBuilder<int>(
                            future: ChatService.instance.unreadCount(
                              widget.currentUsername,
                              otherId,
                            ),
                            builder: (context, s) {
                              if (!s.hasData)
                                return const SizedBox(
                                  width: 60,
                                  child: Text('...'),
                                );
                              final cnt = s.data ?? 0;
                              return Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    cnt > 0 ? '$cnt' : '',
                                    style: TextStyle(
                                      color: cnt > 0 ? Colors.red : Colors.grey,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    '${ts.month}/${ts.day} ${ts.hour.toString().padLeft(2, '0')}:${ts.minute.toString().padLeft(2, '0')}',
                                    style: const TextStyle(
                                      fontSize: 10,
                                      color: Colors.black54,
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder:
                                    (_) => ChatPage(
                                      sender: widget.currentUsername,
                                      doctor: otherId,
                                      isDoctor: true,
                                    ),
                              ),
                            );
                          },
                        );
                      },
                    );
                  },
                );
              } catch (e) {
                debugPrint('Inbox doctor parse error: $e');
                return SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  child: SizedBox(
                    height: MediaQuery.of(context).size.height,
                    child: const Center(child: Text('No conversations yet.')),
                  ),
                );
              }
            },
          ),
        ),
      );
    }

    // If patient -> use PatientInboxPage
    if (_isPatient) {
      return PatientInboxPage(currentUsername: widget.currentUsername);
    }

    // fallback (RHU/admin or unknown): show submissions assigned to this RHU or list chats that include username
    return Scaffold(
      appBar: AppBar(title: const Text('Inbox'), backgroundColor: primaryGreen),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _loadFallbackInbox(),
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting)
            return const Center(child: CircularProgressIndicator());
          final items = snap.data ?? [];
          if (items.isEmpty)
            return const Center(child: Text('No conversations yet.'));
          return ListView.separated(
            padding: const EdgeInsets.all(8),
            itemCount: items.length + 1,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, index) {
              if (index == 0) {
                return ListTile(
                  leading: CircleAvatar(
                    backgroundColor: primaryGreen,
                    child: const Icon(Icons.group, color: Colors.white),
                  ),
                  title: Text(
                    'All Patients',
                    style: TextStyle(
                      color: primaryGreen,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: const Text('View all patient inboxes'),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const CombinedInboxPage(),
                      ),
                    );
                  },
                );
              }

              final it = items[index - 1];
              final other = it['other'] as String;
              final lastMessage = it['lastMessage'] as String;
              final ts = it['timestamp'] as DateTime;

              return FutureBuilder<String>(
                future: NameLookup.instance.getName(other),
                builder: (context, nameSnap) {
                  final display =
                      (nameSnap.connectionState == ConnectionState.done &&
                              nameSnap.hasData)
                          ? nameSnap.data!
                          : other;

                  return ListTile(
                    leading: CircleAvatar(
                      backgroundColor: primaryGreen,
                      child: const Icon(Icons.person, color: Colors.white),
                    ),
                    title: Text(
                      display,
                      style: TextStyle(
                        color: primaryGreen,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: Text(
                      lastMessage.isNotEmpty ? lastMessage : 'No messages yet',
                    ),
                    trailing: FutureBuilder<int>(
                      future: ChatService.instance.unreadCount(
                        widget.currentUsername,
                        other,
                      ),
                      builder: (context, s) {
                        if (!s.hasData)
                          return const SizedBox(width: 60, child: Text('...'));
                        final cnt = s.data ?? 0;
                        return Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              cnt > 0 ? '$cnt' : '',
                              style: TextStyle(
                                color: cnt > 0 ? Colors.red : Colors.grey,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '${ts.month}/${ts.day} ${ts.hour.toString().padLeft(2, '0')}:${ts.minute.toString().padLeft(2, '0')}',
                              style: const TextStyle(
                                fontSize: 10,
                                color: Colors.black54,
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder:
                              (_) => ChatPage(
                                sender: widget.currentUsername,
                                doctor: other,
                                isDoctor: false,
                              ),
                        ),
                      );
                    },
                  );
                },
              );
            },
          );
        },
      ),
    );
  }

  Future<List<Map<String, dynamic>>> _loadFallbackInbox() async {
    final List<Map<String, dynamic>> items = [];
    try {
      final db = FirebaseDatabase.instanceFor(
        app: Firebase.app(),
        databaseURL: kDatabaseUrl,
      );

      // 1) submissions assigned to this RHU/admin (if any)
      final sSnap =
          await db
              .ref()
              .child('submissions')
              .orderByChild('assignedDoctor')
              .equalTo(widget.currentUsername)
              .get();
      if (sSnap.exists && sSnap.value is Map) {
        final raw = Map<dynamic, dynamic>.from(sSnap.value as Map);
        for (final e in raw.entries) {
          final pid = e.key.toString();
          final v = e.value;
          if (v is Map) {
            final vMap = Map<dynamic, dynamic>.from(v);
            final firstname = (vMap['firstname'] ?? '').toString();
            final lastname = (vMap['lastname'] ?? '').toString();
            final fullname =
                (vMap['fullname'] ?? '$firstname $lastname').toString().trim();
            final ts =
                DateTime.tryParse((vMap['timestamp'] ?? '').toString()) ??
                DateTime.now();
            items.add({
              'other': pid,
              'display': fullname.isNotEmpty ? fullname : pid,
              'lastMessage': (vMap['lastMessage'] ?? '').toString(),
              'timestamp': ts,
            });
          }
        }
      }

      // 2) also scan chats root for any chatId that contains this username (best-effort)
      final cSnap = await db.ref().child('chats').get();
      if (cSnap.exists && cSnap.value is Map) {
        final raw = Map<dynamic, dynamic>.from(cSnap.value as Map);
        for (final e in raw.entries) {
          final chatId = e.key.toString();
          if (chatId.contains(widget.currentUsername)) {
            // find the other id
            final parts = chatId.split('::');
            String other = chatId;
            if (parts.length == 2) {
              other = parts[0] == widget.currentUsername ? parts[1] : parts[0];
            }
            // attempt to fetch last message timestamp
            DateTime ts = DateTime.now();
            try {
              final msgSnap =
                  await db
                      .ref()
                      .child('chats')
                      .child(chatId)
                      .child('messages')
                      .orderByChild('timestamp')
                      .limitToLast(1)
                      .get();
              if (msgSnap.exists && msgSnap.value is Map) {
                final msgs = Map<dynamic, dynamic>.from(msgSnap.value as Map);
                final last = msgs.entries.first.value;
                if (last is Map) {
                  final t = (last['timestamp'] ?? '').toString();
                  ts = DateTime.tryParse(t) ?? ts;
                }
              }
            } catch (_) {}
            items.add({
              'other': other,
              'display': other,
              'lastMessage': '',
              'timestamp': ts,
            });
          }
        }
      }

      items.sort(
        (a, b) =>
            (b['timestamp'] as DateTime).compareTo(a['timestamp'] as DateTime),
      );
    } catch (e) {
      debugPrint('Inbox fallback load error: $e');
    }
    return items;
  }
}
