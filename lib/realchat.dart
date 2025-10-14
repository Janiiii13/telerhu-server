import 'package:flutter/material.dart';

class RealChatPage extends StatefulWidget {
  final String sender;
  final String doctor;
  final String initialMessage; // ✅ keep patient info

  const RealChatPage({
    super.key,
    required this.sender,
    required this.doctor,
    required this.initialMessage,
  });

  @override
  State<RealChatPage> createState() => _RealChatPageState();
}

class _RealChatPageState extends State<RealChatPage> {
  final List<Map<String, dynamic>> _messages = [];
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();

    // ✅ Auto-send patient info as system message
    if (widget.initialMessage.isNotEmpty) {
      _messages.add({
        'sender': 'system',
        'text': widget.initialMessage,
        'imagePlaceholder': false,
        'timestamp': DateTime.now(),
      });
    }
  }

  void _sendMessage({String? text}) {
    if (text == null || text.trim().isEmpty) return;

    setState(() {
      _messages.add({
        'sender': widget.sender,
        'text': text,
        'imagePlaceholder': false,
        'timestamp': DateTime.now(),
      });
    });

    _messageController.clear();
    _scrollToBottom();
  }

  void _sendPlaceholderImage() {
    setState(() {
      _messages.add({
        'sender': widget.sender,
        'imagePlaceholder': true,
        'timestamp': DateTime.now(),
      });
    });

    _scrollToBottom();
  }

  void _scrollToBottom() {
    Future.delayed(const Duration(milliseconds: 100), () {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Widget _buildMessage(Map<String, dynamic> message) {
    bool isMe = message['sender'] == widget.sender;
    bool isSystem = message['sender'] == 'system';
    bool isImage = message['imagePlaceholder'] == true;

    return Align(
      alignment:
          isSystem
              ? Alignment.center
              : (isMe ? Alignment.centerRight : Alignment.centerLeft),
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
        padding: const EdgeInsets.all(10),
        constraints: const BoxConstraints(maxWidth: 280),
        decoration: BoxDecoration(
          color:
              isSystem
                  ? Colors.grey[100]
                  : (isMe ? const Color(0xFF2F8D46) : Colors.grey[300]),
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(12),
            topRight: const Radius.circular(12),
            bottomLeft: Radius.circular(isMe || isSystem ? 12 : 0),
            bottomRight: Radius.circular(isMe ? 0 : 12),
          ),
        ),
        child:
            isImage
                ? Column(
                  crossAxisAlignment:
                      isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.image, size: 100, color: Colors.white70),
                    const SizedBox(height: 6),
                    Text(
                      "Image Placeholder",
                      style: TextStyle(
                        color: isMe ? Colors.white : Colors.black87,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ],
                )
                : Text(
                  message['text'],
                  style: TextStyle(
                    color:
                        isSystem
                            ? Colors.black87
                            : (isMe ? Colors.white : Colors.black),
                    fontSize: 16,
                  ),
                ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Color primaryGreen = const Color(0xFF2F8D46);

    return Scaffold(
      appBar: AppBar(
        title: Text('Chat with ${widget.doctor}'),
        backgroundColor: primaryGreen,
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              controller: _scrollController,
              padding: const EdgeInsets.all(10),
              itemCount: _messages.length,
              itemBuilder: (context, index) {
                return _buildMessage(_messages[index]);
              },
            ),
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
                    onSubmitted:
                        (_) => _sendMessage(text: _messageController.text),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.send, color: Colors.green),
                  onPressed: () => _sendMessage(text: _messageController.text),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
