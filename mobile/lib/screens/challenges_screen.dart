import 'dart:convert';
import 'package:flutter/material.dart';
import '../services/api.dart';
import 'challenge_detail_screen.dart';

class ChallengesScreen extends StatefulWidget {
  const ChallengesScreen({super.key});
  @override
  State<ChallengesScreen> createState() => _ChallengesScreenState();
}

class _ChallengesScreenState extends State<ChallengesScreen> {
  List<dynamic> _items = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await Api.get('/api/challenges');
      if (r.statusCode == 200) {
        _items = jsonDecode(r.body);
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

  String _remaining(Map c) {
    if (c['ended'] == true) return 'Terminé';
    final d = DateTime.parse(c['endDate']).difference(DateTime.now());
    if (d.inDays >= 1) return '${d.inDays} j restants';
    if (d.inHours >= 1) return '${d.inHours} h restantes';
    return 'Bientôt fini';
  }

  void _snack(BuildContext context, String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _create() async {
    final name = TextEditingController();
    int type = 1; // 0 = Time Goal, 1 = Ranking Battle
    int days = 7;
    int hours = 5;

    await showDialog(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: const Text('Nouveau challenge'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: name,
                  decoration: const InputDecoration(labelText: 'Nom'),
                ),
                const SizedBox(height: 16),
                SegmentedButton<int>(
                  segments: const [
                    ButtonSegment(value: 1, label: Text('Classement')),
                    ButtonSegment(value: 0, label: Text('Time Goal')),
                  ],
                  selected: {type},
                  onSelectionChanged: (s) => setLocal(() => type = s.first),
                ),
                const SizedBox(height: 8),
                Text(type == 1
                    ? 'Celui qui étudie le plus gagne.'
                    : 'Tout le monde vise le même objectif de temps.'),
                if (type == 0) ...[
                  const SizedBox(height: 16),
                  const Text('Objectif'),
                  Wrap(
                    spacing: 8,
                    children: [1, 2, 5, 10, 20]
                        .map((h) => ChoiceChip(
                              label: Text('$h h'),
                              selected: hours == h,
                              onSelected: (_) => setLocal(() => hours = h),
                            ))
                        .toList(),
                  ),
                ],
                const SizedBox(height: 16),
                const Text('Durée'),
                Wrap(
                  spacing: 8,
                  children: [3, 7, 14, 30]
                      .map((d) => ChoiceChip(
                            label: Text('$d jours'),
                            selected: days == d,
                            onSelected: (_) => setLocal(() => days = d),
                          ))
                      .toList(),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Annuler')),
            FilledButton(
              onPressed: () async {
                if (name.text.trim().isEmpty) {
                  _snack(context, 'Donne un nom au challenge');
                  return;
                }
                try {
                  final r = await Api.post('/api/challenges', {
                    'name': name.text.trim(),
                    'type': type,
                    if (type == 0) 'targetSeconds': hours * 3600,
                    'durationDays': days,
                  });
                  if (!context.mounted) return;
                  if (r.statusCode == 200) {
                    Navigator.pop(context);
                  } else {
                    _snack(context, 'Erreur ${r.statusCode} : ${r.body}');
                  }
                } catch (_) {
                  if (context.mounted) _snack(context, 'Serveur injoignable');
                }
              },
              child: const Text('Créer'),
            ),
          ],
        ),
      ),
    );
    _load();
  }

  Future<void> _joinByCode() async {
    final code = TextEditingController();
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rejoindre un challenge'),
        content: TextField(
          controller: code,
          autofocus: true,
          textCapitalization: TextCapitalization.characters,
          decoration: const InputDecoration(labelText: 'Code (6 caractères)'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Annuler')),
          FilledButton(
            onPressed: () async {
              if (code.text.trim().isEmpty) return;
              try {
                final r = await Api.post(
                    '/api/challenges/join', {'code': code.text.trim()});
                if (!ctx.mounted) return;
                if (r.statusCode == 200) {
                  Navigator.pop(ctx);
                } else {
                  final b = jsonDecode(r.body);
                  _snack(
                      ctx,
                      (b is Map && b['message'] != null)
                          ? b['message']
                          : 'Erreur ${r.statusCode}');
                }
              } catch (_) {
                if (ctx.mounted) _snack(ctx, 'Serveur injoignable');
              }
            },
            child: const Text('Rejoindre'),
          ),
        ],
      ),
    );
    _load();
  }

  Widget _tile(Map c) {
    final isGoal = c['type'] == 0;
    final target = c['targetSeconds'] as int?;
    final mine = c['mySeconds'] as int;
    final ratio = (isGoal && target != null && target > 0)
        ? (mine / target).clamp(0.0, 1.0)
        : null;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () async {
          await Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) => ChallengeDetailScreen(
                      id: c['id'], name: c['name'])));
          _load();
        },
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(c['name'],
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.bold)),
                  ),
                  Text(_remaining(c),
                      style: TextStyle(
                          fontSize: 12,
                          color: c['ended'] == true ? Colors.red : Colors.grey)),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                  '${isGoal ? 'Time Goal' : 'Ranking Battle'}  •  ${c['participants']} participant(s)  •  Code ${c['code']}',
                  style: const TextStyle(fontSize: 12)),
              const SizedBox(height: 12),
              if (ratio != null) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(value: ratio, minHeight: 10),
                ),
                const SizedBox(height: 4),
                Text('${_fmt(mine)} / ${_fmt(target!)}',
                    style: const TextStyle(fontSize: 12)),
              ] else
                Text('Mon temps : ${_fmt(mine)}',
                    style: const TextStyle(fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Challenges'),
        actions: [
          IconButton(
            tooltip: 'Rejoindre par code',
            onPressed: _joinByCode,
            icon: const Icon(Icons.vpn_key_outlined),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _create,
        child: const Icon(Icons.add),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Text(_error!))
              : RefreshIndicator(
                  onRefresh: _load,
                  child: _items.isEmpty
                      ? ListView(children: const [
                          SizedBox(height: 200),
                          Center(
                              child: Text(
                                  'Aucun challenge.\nCrée-en un (+) ou rejoins-en un avec un code.',
                                  textAlign: TextAlign.center)),
                        ])
                      : ListView(
                          padding: const EdgeInsets.all(16),
                          children: _items.map((c) => _tile(c as Map)).toList(),
                        ),
                ),
    );
  }
}