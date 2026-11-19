import 'dart:convert';
import 'package:flutter/material.dart';
import '../services/api.dart';

class GamificationScreen extends StatefulWidget {
  const GamificationScreen({super.key});
  @override
  State<GamificationScreen> createState() => _GamificationScreenState();
}

class _GamificationScreenState extends State<GamificationScreen> {
  Map<String, dynamic>? _me;
  List<dynamic> _weekly = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final a = await Api.get('/api/gamification/me');
      final b = await Api.get('/api/leaderboard/weekly');
      if (a.statusCode == 200 && b.statusCode == 200) {
        _me = jsonDecode(a.body);
        _weekly = jsonDecode(b.body);
        _error = null;
      } else {
        _error = 'Erreur ${a.statusCode}/${b.statusCode}';
      }
    } catch (_) {
      _error = 'Serveur injoignable';
    }
    if (mounted) setState(() => _loading = false);
  }

  String _fmt(int s) {
    final h = s ~/ 3600;
    final m = (s % 3600) ~/ 60;
    if (h > 0) return '${h}h ${m.toString().padLeft(2, '0')}min';
    if (m > 0) return '$m min';
    return '${s}s';
  }

  Widget _levelCard() {
    final xp = _me!['xp'] as int;
    final start = _me!['levelStartXp'] as int;
    final next = _me!['nextLevelXp'] as int;
    final ratio = ((xp - start) / (next - start)).clamp(0.0, 1.0);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Niveau ${_me!['level']}',
                style:
                    const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(value: ratio, minHeight: 12),
            ),
            const SizedBox(height: 4),
            Text('$xp XP  •  prochain niveau à $next XP'),
          ],
        ),
      ),
    );
  }

  Widget _badge(Map b) {
    final unlocked = b['unlocked'] == true;
    final threshold = b['threshold'] as int;
    final progress = b['progress'] as int;
    return Card(
      child: ListTile(
        leading: Opacity(
          opacity: unlocked ? 1 : 0.3,
          child: Text(b['icon'], style: const TextStyle(fontSize: 32)),
        ),
        title: Text(b['name'],
            style: TextStyle(
                fontWeight: FontWeight.bold,
                color: unlocked ? null : Colors.grey)),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(b['description']),
            if (!unlocked) ...[
              const SizedBox(height: 6),
              LinearProgressIndicator(
                  value: threshold == 0 ? 0 : progress / threshold,
                  minHeight: 6),
            ],
          ],
        ),
        trailing: unlocked
            ? const Icon(Icons.check_circle, color: Colors.green)
            : Text('+${b['xpReward']} XP',
                style: const TextStyle(fontSize: 12, color: Colors.grey)),
      ),
    );
  }

  Widget _badgesTab() => RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _levelCard(),
            const SizedBox(height: 12),
            ...(_me!['badges'] as List).map((b) => _badge(b as Map)),
          ],
        ),
      );

  Widget _weeklyTab() => RefreshIndicator(
        onRefresh: _load,
        child: _weekly.isEmpty
            ? ListView(children: const [
                SizedBox(height: 200),
                Center(child: Text('Personne n\'a encore étudié cette semaine.')),
              ])
            : ListView(
                padding: const EdgeInsets.all(16),
                children: _weekly.map((r) {
                  final rank = r['rank'] as int;
                  final me = r['isMe'] == true;
                  final medal = rank == 1
                      ? '🥇'
                      : rank == 2
                          ? '🥈'
                          : rank == 3
                              ? '🥉'
                              : '$rank';
                  return Card(
                    color: me
                        ? Theme.of(context).colorScheme.primaryContainer
                        : null,
                    child: ListTile(
                      leading:
                          Text(medal, style: const TextStyle(fontSize: 22)),
                      title: Text(me ? '${r['username']} (toi)' : r['username']),
                      trailing: Text(_fmt(r['seconds']),
                          style:
                              const TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  );
                }).toList(),
              ),
      );

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Succès'),
          bottom: const TabBar(tabs: [
            Tab(text: 'Badges'),
            Tab(text: 'Classement semaine'),
          ]),
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? Center(child: Text(_error!))
                : TabBarView(children: [_badgesTab(), _weeklyTab()]),
      ),
    );
  }
}