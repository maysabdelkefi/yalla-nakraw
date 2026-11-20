import 'dart:convert';
import 'package:flutter/material.dart';
import '../services/api.dart';
import 'room_live_screen.dart';

class RoomsScreen extends StatefulWidget {
  const RoomsScreen({super.key});

  @override
  State<RoomsScreen> createState() => _RoomsScreenState();
}

class _RoomsScreenState extends State<RoomsScreen> {
  List<dynamic> _rooms = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await Api.get('/api/rooms');
      if (r.statusCode == 200 && mounted) {
        setState(() => _rooms = jsonDecode(r.body));
      }
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  void _showCreateDialog() {
    final nameCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Créer une salle'),
        content: TextField(
          controller: nameCtrl,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Nom de la salle',
            hintText: 'Ex: Révision Maths, Focus Session...',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () async {
              final name = nameCtrl.text.trim();
              if (name.isEmpty) return;
              Navigator.pop(ctx);
              final r = await Api.post('/api/rooms', {'name': name});
              if (r.statusCode == 200 && mounted) {
                final b = jsonDecode(r.body);
                _enterRoom(b['id'], b['name'], b['code']);
              }
            },
            child: const Text('Créer'),
          ),
        ],
      ),
    );
  }

  void _showJoinCodeDialog() {
    final codeCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rejoindre par code'),
        content: TextField(
          controller: codeCtrl,
          autofocus: true,
          textCapitalization: TextCapitalization.characters,
          decoration: const InputDecoration(
            labelText: 'Code de la salle',
            hintText: 'Ex: A1B2C3',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () async {
              final code = codeCtrl.text.trim().toUpperCase();
              if (code.isEmpty) return;
              Navigator.pop(ctx);
              final r = await Api.post('/api/rooms/join-by-code', {'code': code});
              if (r.statusCode == 200 && mounted) {
                final b = jsonDecode(r.body);
                _enterRoom(b['id'], b['name'], b['code']);
              } else if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Code invalide ou salle fermée')),
                );
              }
            },
            child: const Text('Rejoindre'),
          ),
        ],
      ),
    );
  }

  void _enterRoom(int id, String name, String code) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => RoomLiveScreen(roomId: id, roomName: name, roomCode: code),
      ),
    );
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: _rooms.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.meeting_room_outlined, size: 64, color: Colors.grey),
                          const SizedBox(height: 12),
                          const Text('Aucune salle d\'étude ouverte pour le moment.'),
                          const SizedBox(height: 16),
                          FilledButton.icon(
                            icon: const Icon(Icons.add),
                            label: const Text('Créer une salle'),
                            onPressed: _showCreateDialog,
                          ),
                        ],
                      ),
                    )
                  : ListView(
                      padding: const EdgeInsets.all(12),
                      children: _rooms.map((e) {
                        final r = e as Map;
                        return Card(
                          child: ListTile(
                            leading: const CircleAvatar(
                              child: Icon(Icons.meeting_room),
                            ),
                            title: Text(r['name'], style: const TextStyle(fontWeight: FontWeight.bold)),
                            subtitle: Text('Par ${r['creator']} • ${r['currentMembers']} participant(s)'),
                            trailing: FilledButton(
                              onPressed: () => _enterRoom(r['id'], r['name'], r['code']),
                              child: const Text('Rejoindre'),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
            ),
      floatingActionButton: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FloatingActionButton.small(
            heroTag: 'join_code',
            tooltip: 'Rejoindre avec un code',
            onPressed: _showJoinCodeDialog,
            child: const Icon(Icons.pin),
          ),
          const SizedBox(height: 8),
          FloatingActionButton(
            heroTag: 'create_room',
            tooltip: 'Créer une salle',
            onPressed: _showCreateDialog,
            child: const Icon(Icons.add),
          ),
        ],
      ),
    );
  }
}