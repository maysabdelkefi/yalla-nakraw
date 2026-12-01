import 'dart:convert';
import 'package:flutter/material.dart';
import '../services/api.dart';
import '../services/signalr_service.dart';

class RoomLiveScreen extends StatefulWidget {
  final int roomId;
  final String roomName;
  final String roomCode;

  const RoomLiveScreen({
    super.key,
    required this.roomId,
    required this.roomName,
    required this.roomCode,
  });

  @override
  State<RoomLiveScreen> createState() => _RoomLiveScreenState();
}

class _RoomLiveScreenState extends State<RoomLiveScreen> {
  final _msgCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  List<dynamic> _messages = [];
  List<dynamic> _participants = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    await _loadDetails();
    await _loadMessages();

    // Connexion SignalR
    try {
      await SignalRService.joinRoom(widget.roomId);

      SignalRService.hub.on('ReceiveMessage', (args) {
        if (args != null && args.isNotEmpty && mounted) {
          setState(() => _messages.add(args[0]));
          _scrollToBottom();
        }
      });

      SignalRService.hub.on('UserJoined', (args) {
        if (args != null && args.isNotEmpty && mounted) {
          _loadDetails();
        }
      });

      SignalRService.hub.on('UserLeft', (args) {
        if (args != null && args.isNotEmpty && mounted) {
          _loadDetails();
        }
      });
    } catch (e) {
      debugPrint('SignalR error: $e');
    }

    if (mounted) setState(() => _loading = false);
  }

  Future<void> _loadDetails() async {
    final r = await Api.get('/api/rooms/${widget.roomId}');
    if (r.statusCode == 200 && mounted) {
      final b = jsonDecode(r.body);
      setState(() => _participants = b['participants'] ?? []);
    }
  }

  Future<void> _loadMessages() async {
    final r = await Api.get('/api/rooms/${widget.roomId}/messages');
    if (r.statusCode == 200 && mounted) {
      setState(() => _messages = jsonDecode(r.body));
      _scrollToBottom();
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _send() async {
    final t = _msgCtrl.text.trim();
    if (t.isEmpty) return;
    _msgCtrl.clear();
    await SignalRService.sendMessage(widget.roomId, t);
  }

  @override
  void dispose() {
    SignalRService.leaveRoom(widget.roomId);
    Api.post('/api/rooms/${widget.roomId}/leave');
    _msgCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.roomName, style: const TextStyle(fontSize: 18)),
            Text('Code: ${widget.roomCode}',
                style: const TextStyle(fontSize: 12, color: Colors.grey)),
          ],
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                // Bandeau des participants présents
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
                  child: Row(
                    children: [
                      const Icon(Icons.people_outline, size: 20),
                      const SizedBox(width: 8),
                      Text('${_participants.length} présent(s) : '),
                      Expanded(
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: _participants.map((p) {
                              return Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 4),
                                child: Chip(
                                  avatar: CircleAvatar(
                                    child: Text((p['username'] as String)[0].toUpperCase()),
                                  ),
                                  label: Text(p['username']),
                                  visualDensity: VisualDensity.compact,
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),

                // Liste des messages du chat
                Expanded(
                  child: ListView.builder(
                    controller: _scrollCtrl,
                    padding: const EdgeInsets.all(12),
                    itemCount: _messages.length,
                    itemBuilder: (ctx, i) {
                      final m = _messages[i] as Map;
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            CircleAvatar(
                              radius: 16,
                              child: Text((m['username'] as String)[0].toUpperCase()),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    m['username'],
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                    ),
                                  ),
                                  Container(
                                    margin: const EdgeInsets.only(top: 2),
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: Theme.of(context).colorScheme.surfaceContainerHighest,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(m['content']),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),

                // Champ de saisie
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Theme.of(context).cardColor,
                    boxShadow: const [BoxShadow(blurRadius: 4, color: Colors.black12)],
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _msgCtrl,
                          textInputAction: TextInputAction.send,
                          onSubmitted: (_) => _send(),
                          decoration: const InputDecoration(
                            hintText: 'Envoyer un message...',
                            border: InputBorder.none,
                            contentPadding: EdgeInsets.symmetric(horizontal: 12),
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.send),
                        onPressed: _send,
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}