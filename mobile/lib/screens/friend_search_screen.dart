import 'dart:convert';
import 'package:flutter/material.dart';
import '../services/api.dart';

class FriendSearchScreen extends StatefulWidget {
  const FriendSearchScreen({super.key});
  @override
  State<FriendSearchScreen> createState() => _FriendSearchScreenState();
}

class _FriendSearchScreenState extends State<FriendSearchScreen> {
  final _ctrl = TextEditingController();
  List<dynamic> _results = [];
  bool _loading = false;
  bool _searched = false;

  void _snack(String t) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  Future<void> _search() async {
    final q = _ctrl.text.trim();
    if (q.length < 2) {
      _snack('Tape au moins 2 caractères');
      return;
    }
    setState(() => _loading = true);
    try {
      final r = await Api.get(
          '/api/friends/search?q=${Uri.encodeQueryComponent(q)}');
      if (r.statusCode == 200) _results = jsonDecode(r.body);
    } catch (_) {
      if (mounted) _snack('Serveur injoignable');
    }
    if (mounted) {
      setState(() {
        _loading = false;
        _searched = true;
      });
    }
  }

  Future<void> _invite(Map u) async {
    try {
      final r = await Api.post(
          '/api/friends/invite', {'username': u['username']});
      final b = jsonDecode(r.body);
      if (mounted) {
        _snack((b is Map && b['message'] != null)
            ? b['message']
            : 'Erreur ${r.statusCode}');
      }
      await _search();
    } catch (_) {
      if (mounted) _snack('Serveur injoignable');
    }
  }

  Widget _action(Map u) {
    switch (u['relation']) {
      case 'friend':
        return const Icon(Icons.check_circle, color: Colors.green);
      case 'sent':
        return const Text('Envoyée', style: TextStyle(color: Colors.grey));
      case 'received':
        return FilledButton(
            onPressed: () => _invite(u), child: const Text('Accepter'));
      default:
        return FilledButton(
            onPressed: () => _invite(u), child: const Text('Inviter'));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Trouver un ami')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            TextField(
              controller: _ctrl,
              autofocus: true,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _search(),
              decoration: InputDecoration(
                labelText: 'Pseudonyme',
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(
                    icon: const Icon(Icons.search), onPressed: _search),
              ),
            ),
            const SizedBox(height: 12),
            if (_loading) const LinearProgressIndicator(),
            Expanded(
              child: _results.isEmpty
                  ? Center(
                      child: Text(_searched
                          ? 'Aucun étudiant trouvé.'
                          : 'Cherche un étudiant par son pseudo.'))
                  : ListView(
                      children: _results.map((u) {
                        final m = u as Map;
                        return ListTile(
                          leading: CircleAvatar(
                              child: Text(
                                  (m['username'] as String)[0].toUpperCase())),
                          title: Text(m['username']),
                          subtitle: Text('${m['firstName']} ${m['lastName']}'),
                          trailing: _action(m),
                        );
                      }).toList(),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}