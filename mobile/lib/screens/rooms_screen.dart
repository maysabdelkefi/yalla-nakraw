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
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadRooms();
  }

  Future<void> _loadRooms() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await Api.get('/api/rooms');
      if (res.statusCode == 200) {
        setState(() => _rooms = jsonDecode(res.body));
      } else {
        setState(() => _error = 'Erreur ${res.statusCode}');
      }
    } catch (_) {
      setState(() => _error = 'Serveur injoignable');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _enterRoom(int id, String name, String code) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => RoomLiveScreen(
          roomId: id,
          roomName: name,
          roomCode: code,
        ),
      ),
    );
    _loadRooms();
  }

  Future<void> _joinRoom(Map<String, dynamic> room) async {
    final int id = room['id'] as int;
    final String name = room['name'] ?? 'Salle';
    final String code = room['code'] ?? '';

    try {
      final res = await Api.post('/api/rooms/$id/join');
      if (res.statusCode == 200 && mounted) {
        _enterRoom(id, name, code);
      } else if (mounted) {
        _enterRoom(id, name, code);
      }
    } catch (_) {
      _enterRoom(id, name, code);
    }
  }

  void _showJoinByCodeDialog() {
    final codeCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Rejoindre avec un code', style: TextStyle(fontWeight: FontWeight.bold)),
        content: TextField(
          controller: codeCtrl,
          textCapitalization: TextCapitalization.characters,
          maxLength: 6,
          decoration: InputDecoration(
            labelText: 'Code à 6 lettres (ex: ABCDEF)',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Annuler')),
          ElevatedButton(
            onPressed: () async {
              final code = codeCtrl.text.trim().toUpperCase();
              if (code.length != 6) return;
              Navigator.pop(context);
              try {
                final res = await Api.post('/api/rooms/join-by-code', {'code': code});
                if (res.statusCode == 200 && mounted) {
                  final data = jsonDecode(res.body);
                  _enterRoom(data['id'] as int, data['name'] ?? 'Salle', data['code'] ?? code);
                } else if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Code invalide ou salle introuvable')),
                  );
                }
              } catch (_) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Erreur de connexion')),
                  );
                }
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF2563EB),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: const Text('Rejoindre', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _showCreateDialog() {
    final nameCtrl = TextEditingController();
    bool isPrivate = false;

    showDialog(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text('Créer une salle d\'étude', style: TextStyle(fontWeight: FontWeight.bold)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: 'Nom de la salle',
                  hintText: 'Ex: Révision Maths...',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                ),
              ),
              const SizedBox(height: 12),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Salle privée (code secret)'),
                value: isPrivate,
                onChanged: (val) => setDialogState(() => isPrivate = val),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Annuler')),
            ElevatedButton(
              onPressed: () async {
                final name = nameCtrl.text.trim();
                if (name.isEmpty) return;
                Navigator.pop(context);
                try {
                  final res = await Api.post('/api/rooms', {
                    'name': name,
                    'isPrivate': isPrivate,
                    'maxMembers': 10,
                  });
                  if (res.statusCode == 200 && mounted) {
                    final data = jsonDecode(res.body);
                    _enterRoom(data['id'] as int, data['name'] ?? name, data['code'] ?? '');
                  }
                } catch (_) {}
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2563EB),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: const Text('Créer', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
    final cardColor = isDark ? const Color(0xFF1E293B) : Colors.white;
    final borderColor = isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
    final textPrimary = isDark ? Colors.white : const Color(0xFF0F172A);
    final textSecondary = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final accentBlue = isDark ? const Color(0xFF3B82F6) : const Color(0xFF2563EB);

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        leading: IconButton(
          icon: Icon(Icons.arrow_back_rounded, color: textPrimary),
          tooltip: 'Retour',
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Salles d\'étude',
          style: TextStyle(fontWeight: FontWeight.bold, color: textPrimary, fontSize: 20),
        ),
        elevation: 0,
        backgroundColor: Colors.transparent,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Text(_error!, style: TextStyle(color: textSecondary)))
              : _rooms.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.meeting_room_outlined, size: 64, color: textSecondary),
                          const SizedBox(height: 12),
                          Text('Aucune salle ouverte pour le moment', style: TextStyle(color: textSecondary, fontSize: 16)),
                          const SizedBox(height: 16),
                          ElevatedButton.icon(
                            onPressed: _showCreateDialog,
                            icon: const Icon(Icons.add),
                            label: const Text('Créer la première salle'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: accentBlue,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            ),
                          ),
                        ],
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: _loadRooms,
                      child: ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        itemCount: _rooms.length,
                        itemBuilder: (context, i) {
                          final r = _rooms[i] as Map<String, dynamic>;
                          return Container(
                            margin: const EdgeInsets.only(bottom: 12),
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: cardColor,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: borderColor),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.03),
                                  blurRadius: 8,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                            ),
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: isDark ? const Color(0xFF334155) : const Color(0xFFEEF2FF),
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Icon(Icons.meeting_room_rounded, color: accentBlue),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        r['name'] ?? 'Salle',
                                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: textPrimary),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'Par ${r['creator'] ?? 'Étudiant'} • ${r['currentMembers'] ?? 0} participant(s)',
                                        style: TextStyle(color: textSecondary, fontSize: 13),
                                      ),
                                    ],
                                  ),
                                ),
                                ElevatedButton(
                                  onPressed: () => _joinRoom(r),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: accentBlue,
                                    foregroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                  ),
                                  child: const Text('Rejoindre'),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
      floatingActionButton: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FloatingActionButton.small(
            heroTag: 'code_btn',
            tooltip: 'Rejoindre par code',
            backgroundColor: isDark ? const Color(0xFF1E293B) : const Color(0xFFEEF2FF),
            foregroundColor: accentBlue,
            onPressed: _showJoinByCodeDialog,
            child: const Icon(Icons.pin_rounded),
          ),
          const SizedBox(height: 10),
          FloatingActionButton(
            heroTag: 'create_btn',
            tooltip: 'Créer une salle',
            backgroundColor: accentBlue,
            foregroundColor: Colors.white,
            onPressed: _showCreateDialog,
            child: const Icon(Icons.add),
          ),
        ],
      ),
    );
  }
}