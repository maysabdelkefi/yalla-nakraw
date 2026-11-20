import 'dart:convert';
import 'package:flutter/material.dart';
import '../services/api.dart';
import 'friend_search_screen.dart';
import 'rooms_screen.dart';

class FriendsScreen extends StatefulWidget {
  const FriendsScreen({super.key});

  @override
  State<FriendsScreen> createState() => _FriendsScreenState();
}

class _FriendsScreenState extends State<FriendsScreen> {
  List<dynamic> _friends = [];
  List<dynamic> _requests = [];
  List<dynamic> _feed = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final a = await Api.get('/api/friends');
      final b = await Api.get('/api/friends/requests');
      final c = await Api.get('/api/friends/feed');
      if (a.statusCode == 200 && b.statusCode == 200 && c.statusCode == 200) {
        _friends = jsonDecode(a.body);
        _requests = jsonDecode(b.body);
        _feed = jsonDecode(c.body);
        _error = null;
      } else {
        _error = 'Erreur ${a.statusCode}/${b.statusCode}/${c.statusCode}';
      }
    } catch (_) {
      _error = 'Serveur injoignable';
    }
    if (mounted) setState(() => _loading = false);
  }

  void _snack(String t) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  String _fmt(int s) {
    final h = s ~/ 3600;
    final m = (s % 3600) ~/ 60;
    if (h > 0) return '${h}h ${m.toString().padLeft(2, '0')}min';
    if (m > 0) return '$m min';
    return '${s}s';
  }

  String _ago(String iso) {
    final d = DateTime.now().difference(DateTime.parse(iso).toLocal());
    if (d.inMinutes < 1) return 'à l\'instant';
    if (d.inHours < 1) return 'il y a ${d.inMinutes} min';
    if (d.inDays < 1) return 'il y a ${d.inHours} h';
    return 'il y a ${d.inDays} j';
  }

  Future<void> _answer(int id, bool accept) async {
    try {
      if (accept) {
        await Api.post('/api/friends/$id/accept');
      } else {
        await Api.post('/api/friends/$id/decline');
      }
    } catch (_) {
      if (mounted) _snack('Serveur injoignable');
    }
    _load();
  }

  Future<void> _remove(Map f) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Retirer ${f['username']} ?'),
        content: const Text('Vous ne verrez plus vos activités.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Annuler')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Retirer')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await Api.delete('/api/friends/${f['userId']}');
    } catch (_) {
      if (mounted) _snack('Serveur injoignable');
    }
    _load();
  }

  Future<void> _react(Map s) async {
    try {
      final r = await Api.post('/api/friends/feed/${s['id']}/react');
      if (r.statusCode == 200) {
        final b = jsonDecode(r.body);
        setState(() {
          s['reactions'] = b['reactions'];
          s['reactedByMe'] = b['reactedByMe'];
        });
      }
    } catch (_) {
      if (mounted) _snack('Serveur injoignable');
    }
  }

  Widget _empty(String text) => ListView(children: [
        const SizedBox(height: 160),
        Center(child: Text(text, textAlign: TextAlign.center)),
      ]);

  Widget _feedTab() => RefreshIndicator(
        onRefresh: _load,
        child: _feed.isEmpty
            ? _empty('Aucune activité récente.\nAjoute des amis avec le bouton +')
            : ListView(
                padding: const EdgeInsets.all(12),
                children: _feed.map((e) {
                  final s = e as Map;
                  const modes = ['Focus', 'Pomodoro', 'Chrono'];
                  final subject = s['subjectName'] ?? 'Sans matière';
                  final reacted = s['reactedByMe'] == true;
                  return Card(
                    child: ListTile(
                      leading: CircleAvatar(
                          child: Text(
                              (s['username'] as String)[0].toUpperCase())),
                      title: Text(
                          '${s['username']} a étudié ${_fmt(s['durationSeconds'])}'),
                      subtitle: Text(
                          '$subject • ${modes[s['mode']]} • ${_ago(s['startedAt'])}'),
                      trailing: TextButton(
                        onPressed: () => _react(s),
                        child: Text(
                          '👏 ${s['reactions']}',
                          style: TextStyle(
                              fontSize: 16,
                              fontWeight:
                                  reacted ? FontWeight.bold : FontWeight.normal,
                              color: reacted ? null : Colors.grey),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
      );

  Widget _friendsTab() => RefreshIndicator(
        onRefresh: _load,
        child: _friends.isEmpty
            ? _empty('Pas encore d\'amis.\nAjoute-en avec le bouton +')
            : ListView(
                padding: const EdgeInsets.all(12),
                children: _friends.map((e) {
                  final f = e as Map;
                  return Card(
                    child: ListTile(
                      leading: CircleAvatar(
                          child: Text(
                              (f['username'] as String)[0].toUpperCase())),
                      title: Text(f['username']),
                      subtitle: Text(
                          'Cette semaine : ${_fmt(f['weekSeconds'])} • Total : ${_fmt(f['totalSeconds'])}'),
                      trailing: PopupMenuButton<String>(
                        onSelected: (_) => _remove(f),
                        itemBuilder: (_) => const [
                          PopupMenuItem(value: 'rm', child: Text('Retirer')),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
      );

  Widget _requestsTab() => RefreshIndicator(
        onRefresh: _load,
        child: _requests.isEmpty
            ? _empty('Aucune invitation en attente.')
            : ListView(
                padding: const EdgeInsets.all(12),
                children: _requests.map((e) {
                  final r = e as Map;
                  return Card(
                    child: ListTile(
                      leading: CircleAvatar(
                          child: Text(
                              (r['username'] as String)[0].toUpperCase())),
                      title: Text(r['username']),
                      subtitle: const Text('veut être ton ami'),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'Refuser',
                            icon: const Icon(Icons.close, color: Colors.red),
                            onPressed: () => _answer(r['id'], false),
                          ),
                          IconButton(
                            tooltip: 'Accepter',
                            icon: const Icon(Icons.check, color: Colors.green),
                            onPressed: () => _answer(r['id'], true),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
      );

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Communauté'),
          bottom: TabBar(tabs: [
            const Tab(text: 'Activité'),
            const Tab(text: 'Amis'),
            Tab(
                text: _requests.isEmpty
                    ? 'Invitations'
                    : 'Invitations (${_requests.length})'),
            const Tab(text: 'Salles'),
          ]),
        ),
        floatingActionButton: FloatingActionButton(
          onPressed: () async {
            await Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => const FriendSearchScreen()));
            _load();
          },
          child: const Icon(Icons.person_add),
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? Center(child: Text(_error!))
                : TabBarView(
                    children: [
                      _feedTab(),
                      _friendsTab(),
                      _requestsTab(),
                      const RoomsScreen(),
                    ],
                  ),
      ),
    );
  }
}