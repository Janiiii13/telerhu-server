import 'package:flutter/material.dart';
import 'package:firebase_database/firebase_database.dart';
import 'chat_service.dart';
import 'chats.dart';
// removed unused import: firebase_core.dart

const String kDatabaseUrl =
    "https://telerhu-default-rtdb.asia-southeast1.firebasedatabase.app";
const int kPrefetchLimit = 20;

class PatientInboxPage extends StatefulWidget {
  final String currentUsername;
  final String? currentPatientId;

  const PatientInboxPage({
    super.key,
    required this.currentUsername,
    this.currentPatientId,
  });

  @override
  State<PatientInboxPage> createState() => _PatientInboxPageState();
}

class _PatientInboxPageState extends State<PatientInboxPage> {
  final Set<String> _prefetchedChats = {};
  @override
  Widget build(BuildContext context) {
    final Color primaryGreen = const Color(0xFF2F8D46);
    final inboxId = widget.currentPatientId ?? widget.currentUsername;

    return Scaffold(
      appBar: AppBar(title: const Text('Inbox'), backgroundColor: primaryGreen),
      body: RefreshIndicator(
        onRefresh: () async {
          // Trigger a rebuild to refresh the stream
          setState(() {});
        },
        child: StreamBuilder<DatabaseEvent>(
          stream: ChatService.instance.patientInboxStream(inboxId),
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
                      final doctorId = (vMap['doctorId'] ?? '').toString();
                      final doctorName = (vMap['doctorName'] ?? '').toString();
                      final lastMessage =
                          (vMap['lastMessage'] ?? '').toString();
                      final timestampRaw = vMap['timestamp'];
                      DateTime ts = DateTime.now();
                      try {
                        if (timestampRaw is String)
                          ts =
                              DateTime.tryParse(timestampRaw) ?? DateTime.now();
                        if (timestampRaw is int)
                          ts = DateTime.fromMillisecondsSinceEpoch(
                            timestampRaw,
                          );
                      } catch (_) {}
                      return {
                        'conversationId': convoId,
                        'other': doctorId.isNotEmpty ? doctorId : doctorName,
                        'display':
                            doctorName.isNotEmpty
                                ? doctorName
                                : (doctorId.isNotEmpty ? doctorId : convoId),
                        'lastMessage': lastMessage,
                        'timestamp': ts,
                      };
                    } else {
                      return {
                        'conversationId': e.key.toString(),
                        'other': e.key.toString(),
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
                itemCount: items.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final it = items[index];
                  String otherId = it['other'] as String;
                  final convoId = it['conversationId'] as String;
                  final display = it['display'] as String;
                  final lastMessage = it['lastMessage'] as String;
                  final ts = it['timestamp'] as DateTime;

                  // If otherId looks like a display name (contains space) or is empty,
                  // derive the actual partner id from the conversationId so we always pass
                  // a canonical id to ChatPage and unreadCount.
                  if ((otherId.contains(' ') || otherId.isEmpty) &&
                      convoId.contains('::')) {
                    final parts = convoId.split('::');
                    if (parts.length == 2) {
                      otherId =
                          parts.first == inboxId ? parts.last : parts.first;
                    }
                  }

                  // Prefetch when this tile is built (visible). Track prefetched
                  // conversation ids so we don't repeat work.
                  final convoKey = it['conversationId'] as String;
                  if (!_prefetchedChats.contains(convoKey)) {
                    _prefetchedChats.add(convoKey);
                    Future.microtask(
                      () => ChatService.instance
                          .messagesStream(inboxId, otherId)
                          .first
                          .timeout(
                            const Duration(seconds: 5),
                            onTimeout: () => <ChatMessage>[],
                          )
                          .catchError((_) => <ChatMessage>[]),
                    );
                  }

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
                        inboxId,
                        otherId,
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
                                sender: inboxId,
                                doctor: otherId,
                                isDoctor: false,
                              ),
                        ),
                      );
                    },
                  );
                },
              );
            } catch (e) {
              debugPrint('Inbox patient parse error: $e');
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
}
