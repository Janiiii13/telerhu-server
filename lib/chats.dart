// lib/chats.dart
import 'package:flutter/material.dart';
import 'chat_service.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:firebase_core/firebase_core.dart';

const String _kDatabaseUrl =
    "https://telerhu-default-rtdb.asia-southeast1.firebasedatabase.app";

class ChatPage extends StatefulWidget {
  final String sender; // current user's id (doctor or patient or rhu)
  final String doctor; // other participant id (doctor username OR patient id)
  final bool isDoctor; // true when current user is a doctor

  const ChatPage({
    super.key,
    required this.sender,
    required this.doctor,
    required this.isDoctor,
  });

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  late final TextEditingController _messageController;
  late final ScrollController _scrollController;
  late Stream<List<ChatMessage>> _stream;
  final List<ChatMessage> _messages = [];
  bool _receivedFirstEmission = false;

  String? _otherDisplayName;

  // cache id -> display name
  final Map<String, String> _nameCache = {};

  // Expected patient ID for filtering messages to individual conversations
  late final String _expectedPatientId;

  @override
  void initState() {
    super.initState();
    _messageController = TextEditingController();
    _scrollController = ScrollController();

    // Compute expected patient ID for filtering messages to individual conversations
    _expectedPatientId = widget.isDoctor ? widget.doctor : widget.sender;

    final chatId = ChatService.instance.chatIdFor(widget.sender, widget.doctor);
    debugPrint(
      '[ChatPage] init chatId=$chatId sender=${widget.sender} doctor=${widget.doctor} isDoctor=${widget.isDoctor} expectedPatientId=$_expectedPatientId',
    );

    // seed welcome message only if conversation empty
    ChatService.instance.seedIfEmpty(
      widget.sender,
      widget.doctor,
      welcomeFrom: widget.doctor,
      message: 'Hello ${widget.sender}, how can I help you today?',
      patientId: _expectedPatientId,
    );

    _stream = ChatService.instance.messagesStream(widget.sender, widget.doctor);
    // Fallback: stop showing loading spinner after 2s even if no messages yet
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted && !_receivedFirstEmission) {
        debugPrint(
          '[ChatPage] spinner timeout reached for chat ${widget.sender}::${widget.doctor}',
        );
        setState(() {
          _receivedFirstEmission = true;
        });
      }
    });

    _stream.listen((list) {
      debugPrint(
        '[ChatPage] received stream emission for ${widget.sender}::${widget.doctor} count=${list.length}',
      );
      if (!mounted) return;
      // Mark that we've received at least one emission from the stream
      if (!_receivedFirstEmission) {
        _receivedFirstEmission = true;
      }
      // Filter messages to only show those for the specific patient.
      // Some messages may not have `patientId` populated (legacy/missing).
      // In that case we include messages where the `from` or `to` matches
      // the expected patient id so doctor's replies are not accidentally
      // filtered out.
      final filteredList =
          list.where((msg) {
            if (msg.patientId == _expectedPatientId) return true;
            if (msg.patientId.isEmpty) {
              if (msg.from == _expectedPatientId ||
                  msg.to == _expectedPatientId)
                return true;
            }
            return false;
          }).toList();
      setState(() {
        _messages
          ..clear()
          ..addAll(filteredList);
      });
      _prefetchNamesForMessages(filteredList);
      _scrollToBottom();
    });

    // prefetch the other participant's name
    _fetchAndCacheName(widget.doctor).then((name) {
      if (mounted) setState(() => _otherDisplayName = name);
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      ChatService.instance.markRead(widget.sender, widget.doctor);
    });
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _prefetchNamesForMessages(List<ChatMessage> msgs) {
    final ids = <String>{};
    for (final m in msgs) {
      if (m.from.isNotEmpty) ids.add(m.from);
      if (m.originalFrom.isNotEmpty) ids.add(m.originalFrom);
      if (m.viaRhu != null && m.viaRhu!.isNotEmpty) ids.add(m.viaRhu!);
      if (m.patientId.isNotEmpty) ids.add(m.patientId);
    }
    for (final id in ids) {
      if (id.isNotEmpty && !_nameCache.containsKey(id)) {
        _fetchAndCacheName(id).then((_) {
          if (mounted) setState(() {});
        });
      }
    }
  }

  Future<String> _fetchAndCacheName(String id) async {
    if (id.isEmpty) return id;
    if (_nameCache.containsKey(id)) return _nameCache[id]!;

    final db = FirebaseDatabase.instanceFor(
      app: Firebase.app(),
      databaseURL: _kDatabaseUrl,
    );

    try {
      // 1) /users/{id}
      try {
        final uSnap = await db.ref().child('users').child(id).get();
        if (uSnap.exists && uSnap.value is Map) {
          final uMap = Map<String, dynamic>.from(uSnap.value as Map);
          final fullname = (uMap['fullname'] ?? '').toString().trim();
          if (fullname.isNotEmpty) {
            _nameCache[id] = fullname;
            return fullname;
          }
          final fn = (uMap['firstname'] ?? '').toString().trim();
          final ln = (uMap['lastname'] ?? '').toString().trim();
          if (fn.isNotEmpty || ln.isNotEmpty) {
            final name = [fn, ln].where((s) => s.isNotEmpty).join(' ');
            _nameCache[id] = name;
            return name;
          }
        }
      } catch (_) {}

      // 2) /submissions/{id}
      try {
        final sSnap = await db.ref().child('submissions').child(id).get();
        if (sSnap.exists && sSnap.value is Map) {
          final sMap = Map<String, dynamic>.from(sSnap.value as Map);
          final fullname = (sMap['fullname'] ?? '').toString().trim();
          if (fullname.isNotEmpty) {
            _nameCache[id] = fullname;
            return fullname;
          }
          final fn = (sMap['firstname'] ?? '').toString().trim();
          final ln = (sMap['lastname'] ?? '').toString().trim();
          if (fn.isNotEmpty || ln.isNotEmpty) {
            final name = [fn, ln].where((s) => s.isNotEmpty).join(' ');
            _nameCache[id] = name;
            return name;
          }
        }
      } catch (_) {}

      // 3) query submissions where username == id
      try {
        final qSnap =
            await db
                .ref()
                .child('submissions')
                .orderByChild('username')
                .equalTo(id)
                .get();
        if (qSnap.exists && qSnap.value is Map) {
          final raw = Map<dynamic, dynamic>.from(qSnap.value as Map);
          for (final e in raw.entries) {
            if (e.value is Map) {
              final sMap = Map<String, dynamic>.from(e.value as Map);
              final fullname = (sMap['fullname'] ?? '').toString().trim();
              if (fullname.isNotEmpty) {
                _nameCache[id] = fullname;
                return fullname;
              }
              final fn = (sMap['firstname'] ?? '').toString().trim();
              final ln = (sMap['lastname'] ?? '').toString().trim();
              if (fn.isNotEmpty || ln.isNotEmpty) {
                final name = [fn, ln].where((s) => s.isNotEmpty).join(' ');
                _nameCache[id] = name;
                return name;
              }
            }
          }
        }
      } catch (_) {}
    } catch (e) {
      debugPrint('ChatPage._fetchAndCacheName error: $e');
    }

    _nameCache[id] = id;
    return id;
  }

  void _sendMessage() {
    final text = _messageController.text.trim();
    if (text.isEmpty) return;

    final senderType = widget.isDoctor ? 'doctor' : 'patient';
    final patientId = widget.isDoctor ? widget.doctor : widget.sender;

    ChatService.instance.addMessage(
      from: widget.sender,
      to: widget.doctor,
      text: text,
      isImage: false,
      senderType: senderType,
      patientId: patientId,
      originalFrom:
          _nameCache.containsKey(patientId) ? _nameCache[patientId]! : '',
    );
    _messageController.clear();
  }

  void _sendPlaceholderImage() {
    final senderType = widget.isDoctor ? 'doctor' : 'patient';
    final patientId = widget.isDoctor ? widget.doctor : widget.sender;

    ChatService.instance.addMessage(
      from: widget.sender,
      to: widget.doctor,
      text: 'Image',
      isImage: true,
      senderType: senderType,
      patientId: patientId,
      originalFrom:
          _nameCache.containsKey(patientId) ? _nameCache[patientId]! : '',
    );
  }

  void _scrollToBottom() {
    Future.delayed(const Duration(milliseconds: 120), () {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Widget _buildMessageBubble(ChatMessage msg) {
    try {
      final isMe = msg.from == widget.sender;
      final Color myColor = const Color(0xFF2F8D46);

      final radius = BorderRadius.only(
        topLeft: const Radius.circular(12),
        topRight: const Radius.circular(12),
        bottomLeft: Radius.circular(isMe ? 12 : 0),
        bottomRight: Radius.circular(isMe ? 0 : 12),
      );

      final timeString = _formatTime(msg.timestamp);

      final String senderId = msg.from.toString();
      final String senderDisplay =
          _nameCache[senderId] ??
          (senderId == widget.sender ? 'You' : senderId);

      // Determine original/patient display (no local-only variable required)

      final String viaRhuId = (msg.viaRhu ?? '').toString();
      final String? viaRhuDisplay =
          viaRhuId.isNotEmpty ? (_nameCache[viaRhuId] ?? viaRhuId) : null;

      return Align(
        alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
          padding: const EdgeInsets.all(10),
          constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.75,
          ),
          decoration: BoxDecoration(
            color: isMe ? myColor : Colors.grey[300],
            borderRadius: radius,
          ),
          child: Column(
            crossAxisAlignment:
                isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  isMe ? 'You' : senderDisplay,
                  style: TextStyle(
                    fontSize: 12,
                    color: isMe ? Colors.white70 : Colors.black54,
                  ),
                ),
              ),
              if (msg.isImage)
                Column(
                  children: [
                    const Icon(Icons.image, size: 90, color: Colors.white70),
                    const SizedBox(height: 6),
                    Text(
                      'Image Placeholder',
                      style: TextStyle(
                        color: isMe ? Colors.white : Colors.black87,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ],
                )
              else
                Text(
                  msg.text,
                  style: TextStyle(
                    color: isMe ? Colors.white : Colors.black,
                    fontSize: 16,
                  ),
                ),
              const SizedBox(height: 6),
              Text(
                timeString,
                style: TextStyle(
                  fontSize: 10,
                  color: isMe ? Colors.white70 : Colors.black54,
                ),
              ),
              if (viaRhuDisplay != null && viaRhuDisplay.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    'via $viaRhuDisplay',
                    style: const TextStyle(fontSize: 10, color: Colors.black38),
                  ),
                ),
              if (msg.senderType.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    msg.senderType,
                    style: const TextStyle(fontSize: 10, color: Colors.black38),
                  ),
                ),
            ],
          ),
        ),
      );
    } catch (e, st) {
      debugPrint('Error in _buildMessageBubble: $e\n$st');
      final fallbackText = (msg.text.isNotEmpty) ? msg.text : '...';
      return Align(
        alignment: Alignment.centerLeft,
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Colors.grey[300],
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(fallbackText),
        ),
      );
    }
  }

  String _formatTime(DateTime t) {
    final now = DateTime.now();
    final sameDay =
        now.year == t.year && now.month == t.month && now.day == t.day;
    if (sameDay) {
      final hh = t.hour.toString().padLeft(2, '0');
      final mm = t.minute.toString().padLeft(2, '0');
      return '$hh:$mm';
    } else {
      final month = t.month.toString().padLeft(2, '0');
      final day = t.day.toString().padLeft(2, '0');
      final hh = t.hour.toString().padLeft(2, '0');
      final mm = t.minute.toString().padLeft(2, '0');
      return '$month/$day $hh:$mm';
    }
  }

  @override
  Widget build(BuildContext context) {
    const Color primaryGreen = Color(0xFF2F8D46);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: primaryGreen,
        title: Text(
          _otherDisplayName ?? _nameCache[widget.doctor] ?? widget.doctor,
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child:
                  _messages.isEmpty && !_receivedFirstEmission
                      ? const Center(child: CircularProgressIndicator())
                      : (_messages.isEmpty
                          ? const Center(child: Text('No messages yet.'))
                          : ListView.builder(
                            controller: _scrollController,
                            padding: const EdgeInsets.only(top: 12, bottom: 12),
                            itemCount: _messages.length,
                            itemBuilder: (context, index) {
                              final msg = _messages[index];
                              return _buildMessageBubble(msg);
                            },
                          )),
            ),
            const Divider(height: 1),
            Container(
              color: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.photo, color: Colors.green),
                    onPressed: _sendPlaceholderImage,
                  ),
                  Expanded(
                    child: TextField(
                      controller: _messageController,
                      decoration: const InputDecoration(
                        hintText: 'Type a message...',
                        border: InputBorder.none,
                      ),
                      minLines: 1,
                      maxLines: 5,
                      onSubmitted: (_) => _sendMessage(),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.send, color: Colors.green),
                    onPressed: _sendMessage,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
