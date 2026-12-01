import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../services/api.dart';
import 'history_screen.dart';

class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key});
  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  Map<String, dynamic>? _dash;
  List<dynamic> _subjects = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final a = await Api.get('/api/statistics/dashboard');
      final b = await Api.get('/api/statistics/by-subject');
      if (a.statusCode == 200 && b.statusCode == 200) {
        _dash = jsonDecode(a.body);
        _subjects = jsonDecode(b.body);
        _error = null;
      } else {
        _error = 'Erreur ${a.statusCode}/${b.statusCode}';
      }
    } catch (_) {
      _error = 'Serveur injoignable';
    }
    if (mounted) setState(() => _loading = false);
  }

  Color _color(String hex) =>
      Color(int.parse('FF${hex.replaceFirst('#', '')}', radix: 16));

  String _fmt(int s) {
    final h = s ~/ 3600;
    final m = (s % 3600) ~/ 60;
    if (h > 0) return '${h}h ${m.toString().padLeft(2, '0')}min';
    if (m > 0) return '$m min';
    return '${s}s';
  }

  Widget _card(String label, String value) => Expanded(
        child: Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
            child: Column(
              children: [
                Text(value,
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                Text(label,
                    style: const TextStyle(fontSize: 12),
                    textAlign: TextAlign.center),
              ],
            ),
          ),
        ),
      );

  Widget _histogram() {
    final days = (_dash!['last7Days'] as List);
    final maxSec = days
        .map<int>((d) => d['seconds'] as int)
        .fold<int>(0, (a, b) => a > b ? a : b);
    const letters = ['L', 'M', 'M', 'J', 'V', 'S', 'D'];
    return SizedBox(
      height: 170,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: days.map<Widget>((d) {
          final sec = d['seconds'] as int;
          final h = maxSec == 0 ? 0.0 : (sec / maxSec) * 110;
          final weekday = DateTime.parse(d['date']).weekday;
          return Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Text(sec == 0 ? '' : '${(sec / 60).round()}',
                    style: const TextStyle(fontSize: 11)),
                const SizedBox(height: 4),
                Container(
                  height: h < 4 && sec > 0 ? 4 : h,
                  margin: const EdgeInsets.symmetric(horizontal: 6),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primary,
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
                const SizedBox(height: 6),
                Text(letters[weekday - 1],
                    style: const TextStyle(fontWeight: FontWeight.w600)),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Statistiques'),
        actions: [
          IconButton(
            tooltip: 'Exporter mes séances (CSV)',
            icon: const Icon(Icons.file_download_outlined),
            onPressed: _exportCsv,
          ),
          IconButton(
            tooltip: 'Historique',
            icon: const Icon(Icons.history),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const HistoryScreen()),
            ),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Text(_error!))
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      Row(children: [
                        _card('Aujourd\'hui', _fmt(_dash!['todaySeconds'])),
                        _card('Semaine', _fmt(_dash!['weekSeconds'])),
                        _card('Mois', _fmt(_dash!['monthSeconds'])),
                      ]),
                      Row(children: [
                        _card('Total', _fmt(_dash!['totalSeconds'])),
                        _card('Séances', '${_dash!['sessionCount']}'),
                        _card('Moyenne',
                            _fmt(_dash!['averageSessionSeconds'])),
                      ]),
                      Row(children: [
                        _card('Série en cours',
                            '${_dash!['currentStreak']} jour(s)'),
                      ]),
                      const SizedBox(height: 16),
                      const Text('7 derniers jours (minutes)',
                          style: TextStyle(
                              fontSize: 16, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 12),
                      _histogram(),
                      const SizedBox(height: 24),
                      const Text('Répartition par matière',
                          style: TextStyle(
                              fontSize: 16, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 12),
                      if (_subjects.isEmpty)
                        const Text('Pas encore de séance enregistrée.'),
                      ..._subjects.map((s) {
                        final total = _dash!['totalSeconds'] as int;
                        final sec = s['seconds'] as int;
                        final ratio = total == 0 ? 0.0 : sec / total;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(s['name']),
                                  Text(
                                      '${_fmt(sec)}  (${(ratio * 100).round()}%)'),
                                ],
                              ),
                              const SizedBox(height: 4),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(6),
                                child: LinearProgressIndicator(
                                  value: ratio,
                                  minHeight: 10,
                                  color: _color(s['color']),
                                  backgroundColor: Colors.black12,
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                    ],
                  ),
                ),
    );
  }

  Future<void> _exportCsv() async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      messenger.showSnackBar(
        const SnackBar(content: Text('Préparation de l\'export...')),
      );

      final r = await Api.get('/api/statistics/export');
      if (r.statusCode == 200) {
        final dir = await getTemporaryDirectory();
        final file = File('${dir.path}/mes_seances.csv');
        await file.writeAsBytes(r.bodyBytes);

        await SharePlus.instance.share(
          ShareParams(
            files: [XFile(file.path)],
            subject: 'Mes séances d\'étude StudyApp',
          ),
        );
      } else {
        if (!mounted) return;
        messenger.showSnackBar(
          SnackBar(content: Text('Erreur export: ${r.statusCode}')),
        );
      }
    } catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text('Erreur: $e')),
      );
    }
  }
}