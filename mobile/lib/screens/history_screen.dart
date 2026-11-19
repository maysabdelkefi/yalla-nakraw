import 'dart:convert';
import 'package:flutter/material.dart';
import '../services/api.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});
  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final List<dynamic> _items = [];
  int _page = 1;
  bool _loading = true;
  bool _hasMore = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await Api.get('/api/sessions/history?page=$_page');
      if (r.statusCode == 200) {
        final list = jsonDecode(r.body) as List;
        _items.addAll(list);
        _hasMore = list.length == 20;
        _error = null;
      } else {
        _error = 'Erreur ${r.statusCode}';
      }
    } catch (_) {
      _error = 'Serveur injoignable';
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _refresh() async {
    _items.clear();
    _page = 1;
    await _load();
  }

  Color _color(String? hex) => hex == null
      ? Colors.grey
      : Color(int.parse('FF${hex.replaceFirst('#', '')}', radix: 16));

  String _date(String iso) {
    final d = DateTime.parse(iso).toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(d.day)}/${two(d.month)}/${d.year}  ${two(d.hour)}:${two(d.minute)}';
  }

  String _dur(int s) {
    final h = s ~/ 3600;
    final m = (s % 3600) ~/ 60;
    final sec = s % 60;
    if (h > 0) return '${h}h ${m}min';
    if (m > 0) return '${m}min ${sec}s';
    return '${sec}s';
  }

  @override
  Widget build(BuildContext context) {
    const modes = ['Focus', 'Pomodoro', 'Chrono'];
    return Scaffold(
      appBar: AppBar(title: const Text('Historique')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Text(_error!))
              : RefreshIndicator(
                  onRefresh: _refresh,
                  child: _items.isEmpty
                      ? ListView(children: const [
                          SizedBox(height: 200),
                          Center(child: Text('Aucune séance terminée.')),
                        ])
                      : ListView(
                          children: [
                            ..._items.map((s) {
                              final valid = s['isValid'] == true;
                              return ListTile(
                                leading: CircleAvatar(
                                    radius: 10,
                                    backgroundColor: _color(s['subjectColor'])),
                                title: Text(s['subjectName'] ?? 'Sans matière'),
                                subtitle: Text(
                                    '${_date(s['startedAt'])}  •  ${modes[s['mode']]}'),
                                trailing: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(_dur(s['elapsedSeconds']),
                                        style: const TextStyle(
                                            fontWeight: FontWeight.bold)),
                                    if (!valid)
                                      const Text('non comptée',
                                          style: TextStyle(
                                              fontSize: 11, color: Colors.red)),
                                  ],
                                ),
                              );
                            }),
                            if (_hasMore)
                              Padding(
                                padding: const EdgeInsets.all(16),
                                child: OutlinedButton(
                                  onPressed: () {
                                    _page++;
                                    _load();
                                  },
                                  child: const Text('Charger plus'),
                                ),
                              ),
                          ],
                        ),
                ),
    );
  }
}