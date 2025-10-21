// lib/doctor_dashboard.dart
import 'package:flutter/material.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:firebase_core/firebase_core.dart';
import 'chats.dart';
import 'chat_service.dart';
import 'dart:async';
import 'name_lookup.dart';

const String kDatabaseUrl =
    "https://telerhu-default-rtdb.asia-southeast1.firebasedatabase.app";

class DoctorDashboard extends StatefulWidget {
  final String username; // doctor username
  final String doctorName; // display name

  const DoctorDashboard({
    super.key,
    required this.username,
    required this.doctorName,
  });

  @override
  State<DoctorDashboard> createState() => _DoctorDashboardState();
}

class _DoctorDashboardState extends State<DoctorDashboard>
    with SingleTickerProviderStateMixin {
  final Color primaryGreen = const Color(0xFF2F8D46);
  late TabController _tabController;
  String? _specialty;
  bool _loadingProfile = true;
  bool _loadingInbox = true;
  List<Map<String, dynamic>> _inboxItems = [];
  late StreamSubscription<DatabaseEvent> _inboxSubscription;

  // cache patient display names (patientId -> displayName)
  final Map<String, String> _patientNameCache = {};

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadProfile();
    _setupInboxSubscription();
  }

  void _setupInboxSubscription() {
    _inboxSubscription = ChatService.instance
        .doctorInboxStream(widget.username)
        .listen((event) {
          if (!mounted) return;
          final raw = event.snapshot.value;
          if (raw != null) {
            try {
              final rawMap = Map<dynamic, dynamic>.from(raw as Map);
              final items =
                  rawMap.entries.map((e) {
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
                      final ts = _parseTimestamp(
                        vMap['timestamp'] ?? vMap['time'] ?? vMap['createdAt'],
                      );
                      return {
                        'conversationId': convoId,
                        'patientId': patientId,
                        'patientName': patientName,
                        'lastMessage': lastMessage,
                        'timestamp': ts,
                      };
                    } else {
                      return {
                        'conversationId': e.key.toString(),
                        'patientId': '',
                        'patientName': 'Patient',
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

              setState(() {
                _inboxItems = items;
                _loadingInbox = false;
              });

              _prefetchPatientNamesForItems(items);
            } catch (e) {
              debugPrint('DoctorDashboard: inbox subscription parse error: $e');
              _loadFallbackInbox();
            }
          } else {
            _loadFallbackInbox();
          }
        });
  }

  Future<void> _loadFallbackInbox() async {
    final items = await _loadSubmissionsAssignedToDoctor();
    setState(() {
      _inboxItems = items;
      _loadingInbox = false;
    });
    _prefetchPatientNamesForItems(items);
  }

  Future<void> _loadProfile() async {
    try {
      final ref = FirebaseDatabase.instanceFor(
        app: Firebase.app(),
        databaseURL: kDatabaseUrl,
      ).ref().child('users').child(widget.username);
      final snap = await ref.get();
      if (snap.exists && snap.value is Map) {
        final map = Map<String, dynamic>.from(snap.value as Map);
        setState(() {
          _specialty = (map['specialty'] ?? 'General').toString();
          _loadingProfile = false;
        });
      } else {
        setState(() {
          _specialty = 'General';
          _loadingProfile = false;
        });
      }
    } catch (e) {
      setState(() {
        _specialty = 'General';
        _loadingProfile = false;
      });
    }
  }

  DateTime _parseTimestamp(dynamic raw) {
    try {
      if (raw == null) return DateTime.now();
      if (raw is int) {
        if (raw > 1000000000000)
          return DateTime.fromMillisecondsSinceEpoch(raw);
        return DateTime.fromMillisecondsSinceEpoch(raw * 1000);
      }
      if (raw is String) {
        final s = raw.trim();
        final n = int.tryParse(s);
        if (n != null) {
          if (n > 1000000000000) return DateTime.fromMillisecondsSinceEpoch(n);
          return DateTime.fromMillisecondsSinceEpoch(n * 1000);
        }
        final parsed = DateTime.tryParse(s);
        if (parsed != null) return parsed.toLocal();
      }
    } catch (_) {}
    return DateTime.now();
  }

  /// Attempt to fetch display name for a patient id.
  /// Looks into /users/{id} then /submissions/{id} then queries under submissions.
  Future<String> _fetchPatientDisplayName(
    String patientId,
    String fallback,
  ) async {
    if (patientId.isEmpty) {
      return fallback;
    }
    if (_patientNameCache.containsKey(patientId)) {
      return _patientNameCache[patientId]!;
    }

    final db = FirebaseDatabase.instanceFor(
      app: Firebase.app(),
      databaseURL: kDatabaseUrl,
    );

    String? candidateFromMap(Map<dynamic, dynamic> m) {
      try {
        final fullname = (m['fullname'] ?? '').toString().trim();
        if (fullname.isNotEmpty) return fullname;
        final fn = (m['firstname'] ?? '').toString().trim();
        final ln = (m['lastname'] ?? '').toString().trim();
        if (fn.isNotEmpty && ln.isNotEmpty) return '$fn $ln';
        if (fn.isNotEmpty) return fn;
        if (ln.isNotEmpty) return ln;
        final name = (m['name'] ?? '').toString().trim();
        if (name.isNotEmpty) return name;
      } catch (_) {}
      return null;
    }

    try {
      // 1) /users/{patientId}
      try {
        final us = await db.ref().child('users').child(patientId).get();
        if (us.exists && us.value is Map) {
          final m = Map<String, dynamic>.from(us.value as Map);
          final cand = candidateFromMap(m);
          if (cand != null && cand.isNotEmpty) {
            _patientNameCache[patientId] = cand;
            return cand;
          }
        }
      } catch (_) {}

      // 2) /submissions/{patientId}
      try {
        final ss = await db.ref().child('submissions').child(patientId).get();
        if (ss.exists && ss.value is Map) {
          final m = Map<dynamic, dynamic>.from(ss.value as Map);
          final cand = candidateFromMap(m);
          if (cand != null && cand.isNotEmpty) {
            _patientNameCache[patientId] = cand;
            return cand;
          }
        }
      } catch (_) {}

      // 3) query submissions where username == patientId or patientId field
      try {
        final q1 =
            await db
                .ref()
                .child('submissions')
                .orderByChild('username')
                .equalTo(patientId)
                .get();
        if (q1.exists && q1.value is Map) {
          final raw = Map<dynamic, dynamic>.from(q1.value as Map);
          for (final e in raw.entries) {
            if (e.value is Map) {
              final m = Map<dynamic, dynamic>.from(e.value as Map);
              final cand = candidateFromMap(m);
              if (cand != null && cand.isNotEmpty) {
                _patientNameCache[patientId] = cand;
                return cand;
              }
            }
          }
        }
      } catch (_) {}

      // 4) fallback to searching by lastname from fallback text (best-effort)
      try {
        final parts =
            fallback
                .split(' ')
                .map((s) => s.trim())
                .where((s) => s.isNotEmpty)
                .toList();
        if (parts.isNotEmpty) {
          final lastname = parts.length > 1 ? parts.last : parts.first;
          final q2 =
              await db
                  .ref()
                  .child('submissions')
                  .orderByChild('lastname')
                  .equalTo(lastname)
                  .limitToFirst(1)
                  .get();
          if (q2.exists && q2.value is Map) {
            final raw = Map<dynamic, dynamic>.from(q2.value as Map);
            final first = raw.entries.first;
            if (first.value is Map) {
              final m = Map<dynamic, dynamic>.from(first.value as Map);
              final cand = candidateFromMap(m);
              if (cand != null && cand.isNotEmpty) {
                _patientNameCache[patientId] = cand;
                return cand;
              }
            }
          }
        }
      } catch (_) {}
    } catch (e) {
      debugPrint('DoctorDashboard._fetchPatientDisplayName error: $e');
    }

    final finalName = (fallback.isNotEmpty) ? fallback : 'Patient';
    _patientNameCache[patientId] = finalName;
    return finalName;
  }

  /// Fallback path: if doctor_inboxes is empty, list patients under /submissions with assignedDoctor == this doctor
  Future<List<Map<String, dynamic>>> _loadSubmissionsAssignedToDoctor() async {
    try {
      final db = FirebaseDatabase.instanceFor(
        app: Firebase.app(),
        databaseURL: kDatabaseUrl,
      );
      final snap =
          await db
              .ref()
              .child('submissions')
              .orderByChild('assignedDoctor')
              .equalTo(widget.username)
              .get();
      final List<Map<String, dynamic>> items = [];
      if (!snap.exists) {
        return items;
      }
      final raw = snap.value;
      if (raw is Map) {
        for (final e in raw.entries) {
          try {
            final key = e.key.toString();
            final v = e.value;
            if (v is Map) {
              final vMap = Map<dynamic, dynamic>.from(v);
              final firstname = (vMap['firstname'] ?? '').toString();
              final lastname = (vMap['lastname'] ?? '').toString();
              final fullname =
                  (vMap['fullname'] ?? '$firstname $lastname')
                      .toString()
                      .trim();
              final ts = _parseTimestamp(
                vMap['timestamp'] ?? vMap['time'] ?? vMap['createdAt'],
              );
              items.add({
                'conversationId': ChatService.instance.chatIdFor(
                  key,
                  widget.username,
                ),
                'patientId': key,
                'patientName': fullname.isNotEmpty ? fullname : 'Patient',
                'lastMessage': (vMap['lastMessage'] ?? '').toString(),
                'timestamp': ts,
              });
            }
          } catch (_) {}
        }
      }
      items.sort(
        (a, b) =>
            (b['timestamp'] as DateTime).compareTo(a['timestamp'] as DateTime),
      );
      return items;
    } catch (e) {
      debugPrint('DoctorDashboard._loadSubmissionsAssignedToDoctor error: $e');
      return [];
    }
  }

  Widget _buildInboxTab() {
    if (_loadingInbox) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_inboxItems.isEmpty) {
      return RefreshIndicator(
        onRefresh: () async {
          setState(() {
            _loadingInbox = true;
            _inboxItems = [];
          });
          _setupInboxSubscription();
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: SizedBox(
            height: MediaQuery.of(context).size.height,
            child: Center(
              child: Text(
                'No conversations yet.',
                style: TextStyle(color: primaryGreen),
              ),
            ),
          ),
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: () async {
        setState(() {
          _loadingInbox = true;
          _inboxItems = [];
        });
        _setupInboxSubscription();
      },
      child: _buildInboxListView(_inboxItems),
    );
  }

  void _prefetchPatientNamesForItems(List<Map<String, dynamic>> items) {
    final ids = <String>{};
    for (final it in items) {
      final pid = (it['patientId'] ?? '').toString();
      if (pid.isNotEmpty && !_patientNameCache.containsKey(pid)) ids.add(pid);
      final pname = (it['patientName'] ?? '').toString();
      if (pname.isNotEmpty &&
          pid.isNotEmpty &&
          !_patientNameCache.containsKey(pid)) {
        _patientNameCache[pid] = pname;
      }
    }

    for (final id in ids) {
      _fetchPatientDisplayName(id, id)
          .then((name) {
            if (name.isNotEmpty) {
              _patientNameCache[id] = name;
              if (mounted) setState(() {}); // update list once name resolves
            }
          })
          .catchError((_) {});
    }
  }

  Widget _buildInboxListView(List<Map<String, dynamic>> items) {
    return ListView.separated(
      padding: const EdgeInsets.all(8),
      itemCount: items.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final it = items[index];
        final patientId = (it['patientId'] ?? '').toString();
        final storedName = (it['patientName'] ?? '').toString();
        final lastMessage = (it['lastMessage'] ?? '').toString();
        final ts = it['timestamp'] as DateTime;

        final displayNameCandidate =
            (patientId.isNotEmpty && _patientNameCache.containsKey(patientId))
                ? _patientNameCache[patientId]!
                : (storedName.isNotEmpty
                    ? storedName
                    : (patientId.isNotEmpty ? 'Patient' : 'Unknown'));

        return ListTile(
          leading: CircleAvatar(
            backgroundColor: primaryGreen,
            child: const Icon(Icons.person, color: Colors.white),
          ),
          title:
              (patientId.isNotEmpty &&
                      !_patientNameCache.containsKey(patientId))
                  ? FutureBuilder<String>(
                    future: NameLookup.instance.getName(patientId),
                    builder: (context, s) {
                      final d =
                          (s.connectionState == ConnectionState.done &&
                                  s.hasData)
                              ? s.data!
                              : displayNameCandidate;
                      return Text(
                        d,
                        style: TextStyle(
                          color: primaryGreen,
                          fontWeight: FontWeight.w600,
                        ),
                      );
                    },
                  )
                  : Text(
                    displayNameCandidate,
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
              widget.username,
              patientId.isNotEmpty
                  ? patientId
                  : (storedName.isNotEmpty ? storedName : widget.username),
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
                    style: const TextStyle(fontSize: 10, color: Colors.black54),
                  ),
                ],
              );
            },
          ),
          onTap: () {
            // open chat: doctor is current user, other participant is patientId
            final otherId =
                patientId.isNotEmpty
                    ? patientId
                    : (storedName.isNotEmpty ? storedName : widget.username);
            Navigator.push(
              context,
              MaterialPageRoute(
                builder:
                    (_) => ChatPage(
                      sender: widget.username,
                      doctor: otherId,
                      isDoctor: true,
                    ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    _inboxSubscription.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFB2D8B2),
      appBar: AppBar(
        title: Text('Dr. ${widget.doctorName}'),
        backgroundColor: primaryGreen,
        actions: [
          IconButton(
            icon: const Icon(Icons.mail_outline),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder:
                      (_) => Scaffold(
                        appBar: AppBar(
                          title: const Text('Inbox'),
                          backgroundColor: primaryGreen,
                        ),
                        body: _buildInboxTab(),
                      ),
                ),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () => Navigator.pushReplacementNamed(context, '/'),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: const [
              BoxShadow(
                color: Colors.black26,
                blurRadius: 15,
                offset: Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            children: [
              Text(
                'Patient Submissions',
                style: TextStyle(
                  fontSize: 24,
                  color: primaryGreen,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              if (_loadingProfile)
                const LinearProgressIndicator()
              else
                Text(
                  'Specialty: ${_specialty ?? 'General'}',
                  style: TextStyle(color: primaryGreen),
                ),
              const SizedBox(height: 14),
              TabBar(
                controller: _tabController,
                labelColor: primaryGreen,
                indicatorColor: primaryGreen,
                tabs: const [Tab(text: 'Inbox'), Tab(text: 'Video Call')],
              ),
              const SizedBox(height: 10),
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    // inbox tab
                    _buildInboxTab(),

                    // Video Call tab (placeholder)
                    Center(
                      child: Text(
                        'Video Call queue (implement your flow)',
                        style: TextStyle(color: primaryGreen),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
