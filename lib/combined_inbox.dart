import 'package:flutter/material.dart';
import 'package:firebase_database/firebase_database.dart';
import 'chat_service.dart';
import 'chats.dart';
import 'name_lookup.dart';

const int kPrefetchLimit = 20;

class CombinedInboxPage extends StatefulWidget {
  const CombinedInboxPage({super.key});

  @override
  State<CombinedInboxPage> createState() => _CombinedInboxPageState();
}

class _CombinedInboxPageState extends State<CombinedInboxPage> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  /// Return a display name for the doctor who sent the last message in the
  /// conversation identified by [convoId]. Uses [fallbackDoctorName] or
  /// [doctorId] when a doctor cannot be resolved from messages.
  Future<String> _lastReplierNameFor(
    String convoId,
    String fallbackDoctorName,
    String doctorId,
  ) async {
    if (convoId.isEmpty)
      return fallbackDoctorName.isNotEmpty ? fallbackDoctorName : doctorId;
    final parts = convoId.split('::');
    if (parts.length != 2)
      return fallbackDoctorName.isNotEmpty ? fallbackDoctorName : doctorId;
    final a = parts[0];
    final b = parts[1];

    try {
      // Try to get the first emission from the messages stream (cached or loaded).
      List<ChatMessage> msgs = [];
      try {
        msgs = await ChatService.instance
            .messagesStream(a, b)
            .first
            .timeout(const Duration(seconds: 2));
      } catch (_) {
        // Fallback to synchronous cache if stream did not produce quickly.
        msgs = ChatService.instance.getMessages(a, b);
      }

      if (msgs.isEmpty)
        return fallbackDoctorName.isNotEmpty ? fallbackDoctorName : doctorId;

      final last = msgs.last;
      // If the last sender is a doctor (by senderType) or matches the stored doctorId,
      // resolve and return their display name.
      if (last.senderType == 'doctor' ||
          (doctorId.isNotEmpty && last.from == doctorId)) {
        try {
          final n = await NameLookup.instance.getName(last.from);
          if (n.isNotEmpty) return n;
        } catch (_) {}
        return last.from.isNotEmpty
            ? last.from
            : (fallbackDoctorName.isNotEmpty ? fallbackDoctorName : doctorId);
      }
    } catch (_) {}

    // Default fallback: existing doctor name stored in inbox or id.
    return fallbackDoctorName.isNotEmpty ? fallbackDoctorName : doctorId;
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Color primaryGreen = const Color(0xFF2F8D46);

    return Scaffold(
      appBar: AppBar(
        title: const Text('All Patient Inboxes'),
        backgroundColor: primaryGreen,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: TextField(
              controller: _searchController,
              decoration: const InputDecoration(
                hintText: 'Search by patient id, doctor, or message',
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(),
              ),
              onChanged: (v) => setState(() => _searchQuery = v),
            ),
          ),
          Expanded(
            child: StreamBuilder<DatabaseEvent>(
              stream: ChatService.instance.allPatientInboxesStream(),
              builder: (context, snap) {
                if (snap.connectionState == ConnectionState.waiting)
                  return const Center(child: CircularProgressIndicator());
                if (!snap.hasData || snap.data!.snapshot.value == null)
                  return const Center(child: Text('No conversations yet.'));

                try {
                  final rawRoot = Map<dynamic, dynamic>.from(
                    snap.data!.snapshot.value as Map,
                  );
                  // Each child is patientId -> { chatId: { ... } }
                  final List<Map<String, dynamic>> items = [];
                  rawRoot.forEach((patientId, chatsAny) {
                    if (chatsAny is Map) {
                      final chatsMap = Map<dynamic, dynamic>.from(chatsAny);
                      chatsMap.forEach((chatKey, chatAny) {
                        if (chatAny is Map) {
                          final m = Map<dynamic, dynamic>.from(chatAny);
                          final convoId =
                              (m['conversationId'] ?? chatKey ?? '').toString();
                          final doctorId = (m['doctorId'] ?? '').toString();
                          final doctorName = (m['doctorName'] ?? '').toString();
                          final lastMessage =
                              (m['lastMessage'] ?? '').toString();
                          final timestampRaw = m['timestamp'];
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

                          items.add({
                            'patientId': patientId.toString(),
                            'convoId': convoId,
                            'doctorId': doctorId,
                            'doctorName': doctorName,
                            'lastMessage': lastMessage,
                            'timestamp': ts,
                          });
                        }
                      });
                    }
                  });

                  items.sort(
                    (a, b) => (b['timestamp'] as DateTime).compareTo(
                      a['timestamp'] as DateTime,
                    ),
                  );

                  // Apply local filtering based on the search query (patientId, doctorName, lastMessage)
                  final q = _searchQuery.trim().toLowerCase();
                  if (q.isNotEmpty) {
                    items.retainWhere((it) {
                      final pid = (it['patientId'] as String).toLowerCase();
                      final doc = (it['doctorName'] as String).toLowerCase();
                      final last = (it['lastMessage'] as String).toLowerCase();
                      return pid.contains(q) ||
                          doc.contains(q) ||
                          last.contains(q);
                    });
                  }

                  return ListView.separated(
                    padding: const EdgeInsets.all(8),
                    itemCount: items.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final it = items[index];
                      final patientId = it['patientId'] as String;
                      final doctorId = it['doctorId'] as String;
                      final rawDoctorName = it['doctorName'] as String;
                      final convoId = it['convoId'] as String;
                      final lastMessage = it['lastMessage'] as String;
                      final ts = it['timestamp'] as DateTime;

                      // Prefetch messages for top conversations so ChatPage opens instantly
                      final partnerIdCandidate =
                          doctorId.isNotEmpty ? doctorId : rawDoctorName;
                      if (index <= kPrefetchLimit) {
                        if (partnerIdCandidate.isNotEmpty) {
                          Future.microtask(
                            () => ChatService.instance
                                .messagesStream(patientId, partnerIdCandidate)
                                .first
                                .timeout(
                                  const Duration(seconds: 5),
                                  onTimeout: () => <ChatMessage>[],
                                )
                                .catchError((_) => <ChatMessage>[]),
                          );
                        } else if (convoId.contains('::')) {
                          final parts = convoId.split('::');
                          if (parts.length == 2) {
                            final partner =
                                parts[0] == patientId ? parts[1] : parts[0];
                            Future.microtask(
                              () => ChatService.instance
                                  .messagesStream(patientId, partner)
                                  .first
                                  .timeout(
                                    const Duration(seconds: 5),
                                    onTimeout: () => <ChatMessage>[],
                                  )
                                  .catchError((_) => <ChatMessage>[]),
                            );
                          }
                        }
                      }

                      return FutureBuilder<String>(
                        future: NameLookup.instance.getName(patientId),
                        builder: (context, patientSnap) {
                          final patientDisplay =
                              (patientSnap.connectionState ==
                                          ConnectionState.done &&
                                      patientSnap.hasData)
                                  ? patientSnap.data!
                                  : patientId;

                          return ListTile(
                            leading: CircleAvatar(
                              backgroundColor: primaryGreen,
                              child: const Icon(
                                Icons.person,
                                color: Colors.white,
                              ),
                            ),
                            title: Text(
                              patientDisplay,
                              style: TextStyle(
                                color: primaryGreen,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: FutureBuilder<String>(
                              future:
                                  (rawDoctorName.isNotEmpty)
                                      ? Future.value(rawDoctorName)
                                      : (convoId.isNotEmpty
                                          ? _lastReplierNameFor(
                                            convoId,
                                            rawDoctorName,
                                            doctorId,
                                          )
                                          : (doctorId.isNotEmpty
                                              ? NameLookup.instance.getName(
                                                doctorId,
                                              )
                                              : Future.value(''))),
                              builder: (context, docSnap) {
                                final docLabel =
                                    (docSnap.connectionState ==
                                                ConnectionState.done &&
                                            docSnap.hasData)
                                        ? (docSnap.data ?? '')
                                        : (rawDoctorName.isNotEmpty
                                            ? rawDoctorName
                                            : (doctorId.isNotEmpty
                                                ? doctorId
                                                : ''));
                                return Text(
                                  docLabel.isNotEmpty
                                      ? '$docLabel · $lastMessage'
                                      : lastMessage,
                                );
                              },
                            ),
                            trailing: Text(
                              '${ts.month}/${ts.day} ${ts.hour.toString().padLeft(2, '0')}:${ts.minute.toString().padLeft(2, '0')}',
                              style: const TextStyle(
                                fontSize: 10,
                                color: Colors.black54,
                              ),
                            ),
                            onTap: () {
                              // Ensure we pass canonical partner id (doctor username) to ChatPage.
                              String partnerId =
                                  doctorId.isNotEmpty
                                      ? doctorId
                                      : rawDoctorName;

                              // If doctor id is empty but convoId is present, derive the partner id
                              // from convoId (chatId is symmetric so split and pick the non-patient part).
                              if ((partnerId.isEmpty ||
                                      partnerId.contains(' ')) &&
                                  convoId.isNotEmpty &&
                                  convoId.contains('::')) {
                                final parts = convoId.split('::');
                                if (parts.length == 2) {
                                  partnerId =
                                      parts[0] == patientId
                                          ? parts[1]
                                          : parts[0];
                                }
                              }

                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder:
                                      (_) => ChatPage(
                                        sender: patientId,
                                        doctor: partnerId,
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
                } catch (e) {
                  debugPrint('CombinedInbox parse error: $e');
                  return const Center(child: Text('No conversations yet.'));
                }
              },
            ),
          ),
        ],
      ),
    );
  }
}
