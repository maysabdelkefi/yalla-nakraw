import 'dart:convert';
import 'package:flutter/material.dart';
import '../services/api.dart';

class SubjectsScreen extends StatefulWidget {
  const SubjectsScreen({super.key});
  @override
  State<SubjectsScreen> createState() => _SubjectsScreenState();
}

class _SubjectsScreenState extends State<SubjectsScreen> {
  static const _palette = [
    '#4F46E5', '#EF4444', '#10B981', '#F59E0B', '#EC4899', '#06B6D4'
  ];
  List<dynamic> _subjects = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Color _color(String hex) =>
      Color(int.parse('FF${hex.replaceFirst('#', '')}', radix: 16));

  Future<void> _load() async {
    try {
      final r = await Api.get('/api/subjects');
      if (r.statusCode == 200) _subjects = jsonDecode(r.body);
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _delete(int id) async {
    await Api.delete('/api/subjects/$id');
    _load();
  }

  Future<void> _add() async {
    final name = TextEditingController();
    String color = _palette[0];
    await showDialog(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: const Text('Nouvelle matière'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: name,
                autofocus: true,
                decoration: const InputDecoration(labelText: 'Nom'),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                children: _palette
                    .map((c) => GestureDetector(
                          onTap: () => setLocal(() => color = c),
                          child: CircleAvatar(
                            backgroundColor: _color(c),
                            radius: 16,
                            child: color == c
                                ? const Icon(Icons.check,
                                    size: 16, color: Colors.white)
                                : null,
                          ),
                        ))
                    .toList(),
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Annuler')),
            FilledButton(
              onPressed: () async {
                if (name.text.trim().isEmpty) return;
                await Api.post(
                    '/api/subjects', {'name': name.text.trim(), 'color': color});
                if (context.mounted) Navigator.pop(context);
              },
              child: const Text('Ajouter'),
            ),
          ],
        ),
      ),
    );
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Matières')),
      floatingActionButton: FloatingActionButton(
        onPressed: _add,
        child: const Icon(Icons.add),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _subjects.isEmpty
              ? const Center(child: Text('Aucune matière. Ajoute-en une avec +'))
              : ListView(
                  children: _subjects
                      .map((s) => ListTile(
                            leading: CircleAvatar(
                                backgroundColor: _color(s['color']), radius: 10),
                            title: Text(s['name']),
                            trailing: IconButton(
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () => _delete(s['id']),
                            ),
                          ))
                      .toList(),
                ),
    );
  }
}