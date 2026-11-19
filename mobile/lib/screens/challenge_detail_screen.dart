import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/api.dart';

class ChallengeDetailScreen extends StatefulWidget {
  final int id;
  final String name;
  const ChallengeDetailScreen({super.key, required this.id, required this.name});
  @override
  State<ChallengeDetailScreen> createState() => _ChallengeDetailScreenState();
}

class _ChallengeDetailScreenState extends State<ChallengeDetailScreen> {
  Map<String, dynamic>? _challenge;
  List<dynamic> _ranking = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await Api.get('/api/challenges/${widget.id}/ranking');
      if (r.statusCode == 200) {
        final data = jsonDecode(r.body);
        _challenge = data['challenge'];
        _ranking = data['ranking'];
        _error = null;
      } else {
        _error = 'Erreur ${r.statusCode}';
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

  String _date(String iso) {
    final d = DateTime.parse(iso).toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(d.day)}/${two(d.month)}/${d.year}';
  }

  Widget _header() {
    final c = _challenge!;
    final isGoal = c['type'] == 0;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(isGoal ? 'Time Goal' : 'Ranking Battle',
                style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            if (isGoal && c['targetSeconds'] != null)
              Text('Objectif : ${_fmt(c['targetSeconds'])}'),
            Text('Du ${_date(c['startDate'])} au ${_date(c['endDate'])}'),
            if (c['ended'] == true)
              const Text('Challenge terminé',
                  style: TextStyle(color: Colors.red)),
            const SizedBox(height: 12),
            Row(
              children: [
                const Text('Code : '),
                Text(c['code'],
                    style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 2)),
                IconButton(
                  tooltip: 'Copier',
                  icon: const Icon(Icons.copy, size: 18),
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: c['code']));
                    ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Code copié')));
                  },
                ),
              ],
            ),
            const Text('Partage ce code pour inviter des amis.',
                style: TextStyle(fontSize: 12, color: Colors.grey)),
          ],
        ),
      ),
    );
  }

  Widget _row(Map r) {
    final isGoal = _challenge!['type'] == 0;
    final target = _challenge!['targetSeconds'] as int?;
    final secs = r['seconds'] as int;
    final me = r['isMe'] == true;
    final rank = r['rank'] as int;
    final medal = rank == 1 ? '🥇' : rank == 2 ? '🥈' : rank == 3 ? '🥉' : '$rank';

    return Card(
      color: me ? Theme.of(context).colorScheme.primaryContainer : null,
      child: ListTile(
        leading: Text(medal, style: const TextStyle(fontSize: 22)),
        title: Text(me ? '${r['username']} (toi)' : r['username'],
            style: TextStyle(
                fontWeight: me ? FontWeight.bold : FontWeight.normal)),
        subtitle: (isGoal && target != null && target > 0)
            ? Padding(
                padding: const EdgeInsets.only(top: 6),
                child: LinearProgressIndicator(
                    value: (secs / target).clamp(0.0, 1.0), minHeight: 6),
              )
            : null,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (r['completed'] == true)
              const Padding(
                padding: EdgeInsets.only(right: 6),
                child: Icon(Icons.check_circle, color: Colors.green),
              ),
            Text(_fmt(secs),
                style: const TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.name)),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Text(_error!))
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      _header(),
                      const SizedBox(height: 16),
                      const Text('Classement',
                          style: TextStyle(
                              fontSize: 16, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      ..._ranking.map((r) => _row(r as Map)),
                    ],
                  ),
                ),
    );
  }
}