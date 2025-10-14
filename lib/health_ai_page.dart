import 'package:flutter/material.dart';
import 'chat_real_doctor.dart';
import 'package:google_generative_ai/google_generative_ai.dart';

class HealthAIPage extends StatefulWidget {
  const HealthAIPage({super.key});

  @override
  State<HealthAIPage> createState() => _HealthAIPageState();
}

class _HealthAIPageState extends State<HealthAIPage> {
  final TextEditingController _controller = TextEditingController();
  final List<Map<String, String>> _messages = []; // chat history
  final List<List<Map<String, String>>> _chatHistory = []; // stores past chats

  // 🔑 Put your Gemini API key here
  final String _apiKey = "AIzaSyDaZiHWsaxTCtN655reokS5ofOA74mwJfg";
  late final GenerativeModel _model;

  @override
  void initState() {
    super.initState();
    _model = GenerativeModel(model: "gemini-1.5-flash", apiKey: _apiKey);
  }

  Future<void> _sendMessage(String text) async {
    if (text.trim().isEmpty) return;

    setState(() {
      _messages.add({"role": "user", "text": text});
    });

    _controller.clear();

    try {
      List<Content> prompt = [];

      // ✅ System instruction: restrict AI to health domain
      prompt.add(
        Content.text(
          "You are a helpful AI specialized in health and medical advice. "
          "Answer only questions related to health, symptoms, or medicine. "
          "Do not provide unrelated information."
          "Answer on the language or dialect used in questions or prompt.",
        ),
      );

      // Add conversation history
      for (var msg in _messages) {
        if (msg["role"] == "user") {
          prompt.add(Content.text("User: ${msg["text"]}"));
        } else {
          prompt.add(Content.text("AI: ${msg["text"]}"));
        }
      }

      final response = await _model.generateContent(prompt);

      String aiText = (response.text ?? "⚠️ AI did not return a response.")
          .replaceAll('*', '');

      setState(() {
        _messages.add({"role": "ai", "text": aiText});
      });
    } catch (e) {
      setState(() {
        _messages.add({"role": "ai", "text": "❌ Error talking to Gemini: $e"});
      });
    }
  }

  void _newChat() {
    if (_messages.isNotEmpty) {
      _chatHistory.add(List.from(_messages));
    }
    setState(() {
      _messages.clear();
    });
  }

  void _askDoctor() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const RealDoctorChat(username: ''),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Color primaryGreen = const Color(0xFF2F8D46);

    return Scaffold(
      appBar: AppBar(
        title: const Text("Health AI"),
        backgroundColor: primaryGreen,
        foregroundColor: Colors.white,
        actions: [
          Builder(
            builder:
                (context) => IconButton(
                  icon: const Icon(Icons.history),
                  tooltip: "Chat History",
                  onPressed: () {
                    Scaffold.of(context).openEndDrawer();
                  },
                ),
          ),
        ],
      ),

      // Drawer for chat history
      endDrawer: Drawer(
        child: Column(
          children: [
            DrawerHeader(
              decoration: BoxDecoration(color: primaryGreen),
              child: const Align(
                alignment: Alignment.bottomLeft,
                child: Text(
                  "Chat History",
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
            Expanded(
              child:
                  _chatHistory.isEmpty
                      ? const Center(child: Text("No previous chats"))
                      : ListView.builder(
                        itemCount: _chatHistory.length,
                        itemBuilder: (context, index) {
                          final chat = _chatHistory[index];
                          final preview =
                              chat.isNotEmpty
                                  ? chat.first["text"]!
                                  : "Empty Chat";
                          return ListTile(
                            leading: const Icon(Icons.chat_bubble_outline),
                            title: Text("Chat ${index + 1}"),
                            subtitle: Text(
                              preview,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            onTap: () {
                              Navigator.pop(context); // close drawer
                              setState(() {
                                _messages
                                  ..clear()
                                  ..addAll(chat);
                              });
                            },
                          );
                        },
                      ),
            ),
          ],
        ),
      ),

      body: Column(
        children: [
          // Conversation area
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: _messages.length,
              itemBuilder: (context, index) {
                final msg = _messages[index];
                final isUser = msg["role"] == "user";
                return Align(
                  alignment:
                      isUser ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: isUser ? primaryGreen : Colors.grey.shade200,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Text(
                      msg["text"]!,
                      style: TextStyle(
                        fontSize: 15,
                        color: isUser ? Colors.white : Colors.black87,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),

          // Quick suggestion chips
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.all(8),
            child: Row(
              children: [
                _quickChip("Headache"),
                _quickChip("Fever"),
                _quickChip("Cough"),
                _quickChip("Vomiting"),
              ],
            ),
          ),

          // Input + Ask Doctor button
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.grey.shade100,
              border: const Border(top: BorderSide(color: Colors.black12)),
            ),
            child: Column(
              children: [
                // ✅ Ask a Real Doctor button above chat input
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primaryGreen,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: const Icon(
                      Icons.medical_services,
                      color: Colors.white,
                    ),
                    label: const Text(
                      "Ask a Real Doctor",
                      style: TextStyle(fontSize: 16, color: Colors.white),
                    ),
                    onPressed: _askDoctor,
                  ),
                ),
                const SizedBox(height: 12),

                // Chat input row
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: Colors.black26),
                        ),
                        child: TextField(
                          controller: _controller,
                          decoration: const InputDecoration(
                            hintText: "Ask Health AI...",
                            border: InputBorder.none,
                          ),
                          onSubmitted: _sendMessage,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    CircleAvatar(
                      backgroundColor: primaryGreen,
                      child: IconButton(
                        icon: const Icon(
                          Icons.send,
                          color: Colors.white,
                          size: 20,
                        ),
                        onPressed: () => _sendMessage(_controller.text),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),

      // New Chat floating button
      floatingActionButton: Padding(
        padding: const EdgeInsets.only(bottom: 200),
        child: FloatingActionButton.small(
          onPressed: _newChat,
          backgroundColor: primaryGreen,
          child: const Icon(Icons.add, color: Colors.white),
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
    );
  }

  Widget _quickChip(String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: ActionChip(
        label: Text(text),
        onPressed: () => _sendMessage(text),
        backgroundColor: Colors.grey.shade200,
      ),
    );
  }
}
