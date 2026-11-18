import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import '../services/api.dart';
import 'login_screen.dart';

class TimerScreen extends StatefulWidget {
  const TimerScreen({super.key});
  @override
  State<TimerScreen> createState() => _TimerScreenState();
}

class _TimerScreenState extends State<TimerScreen> {
  // 0 = Running, 1 = Paused, null = pas de séance
  int? _status;
  int _baseSeconds = 0; // temps écoulé donné par le serveur
  DateTime _baseTime = DateTime.now(); // moment local où on l'a reçu
  Timer? _ticker;
  int _display = 0;
  String? _message;
  Map<String, dynamic>? _stats;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    _restore();
    _loadStats();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  void _tick() {
    if (_status == 0) {
      final extra = DateTime.now().difference(_baseTime).inSeconds;
      setState(() => _display = _baseSeconds + extra);
    }
  }

  void _applySession(Map<String, dynamic>? s) {
    setState(() {
      if (s == null || s['status'] == 2) {
        _status = null;
        _display = 0;
        _baseSeconds = 0;
      } else {
        _status = s['status'];
        _baseSeconds = s['elapsedSeconds'];
        _baseTime = DateTime.now();
        _display = _baseSeconds;
      }
    });
  }

  // Récupère une séance en cours (après fermeture de l'app)
  Future<void> _restore() async {
    try {
      final r = await Api.get('/api/sessions/current');
      if (r.statusCode == 200) {
        _applySession(jsonDecode(r.body));
      } else if (r.statusCode == 401) {
        _logout();
      }
    } catch (_) {
      setState(() => _message = 'Serveur injoignable');
    }
  }

  Future<void> _loadStats() async {
    try {
      final r = await Api.get('/api/statistics/dashboard');
      if (r.statusCode == 200) setState(() => _stats = jsonDecode(r.body));
    } catch (_) {}
  }

  Future<void> _action(String name, [Map<String, dynamic>? body]) async {
    try {
      final r = await Api.post('/api/sessions/$name', body);
      final data = jsonDecode(r.body);
      if (r.statusCode == 200) {
        setState(() => _message = null);
        _applySession(data);
        if (name == 'stop') {
          final ok = data['isValid'] == true;
          setState(() => _message = ok
              ? 'Séance enregistrée : ${_fmt(data['elapsedSeconds'])}'
              : 'Séance trop courte (moins de 60 s), non comptée');
          _loadStats();
        }
      } else {
        setState(() => _message = data['message'] ?? 'Erreur ${r.statusCode}');
      }
    } catch (_) {
      setState(() => _message = 'Serveur injoignable');
    }
  }

  Future<void> _logout() async {
    await Api.saveToken(null);
    if (!mounted) return;
    Navigator.pushReplacement(
        context, MaterialPageRoute(builder: (_) => const LoginScreen()));
  }

  String _fmt(int s) {
    final h = (s ~/ 3600).toString().padLeft(2, '0');
    final m = ((s % 3600) ~/ 60).toString().padLeft(2, '0');
    final sec = (s % 60).toString().padLeft(2, '0');
    return '$h:$m:$sec';
  }

  @override
  Widget build(BuildContext context) {
    final running = _status == 0;
    final paused = _status == 1;
    final idle = _status == null;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Timer'),
        actions: [
          IconButton(onPressed: _logout, icon: const Icon(Icons.logout))
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            const SizedBox(height: 24),
            Text(_fmt(_display),
                style: const TextStyle(
                    fontSize: 64,
                    fontWeight: FontWeight.w300,
                    fontFeatures: [FontFeature.tabularFigures()])),
            const SizedBox(height: 8),
            Text(idle
                ? 'Prêt à étudier'
                : running
                    ? 'En étude...'
                    : 'En pause'),
            const SizedBox(height: 32),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (idle)
                  FilledButton.icon(
                    onPressed: () =>
                        _action('start', {'mode': 2}), // 2 = Stopwatch
                    icon: const Icon(Icons.play_arrow),
                    label: const Text('Démarrer'),
                  ),
                if (running)
                  FilledButton.icon(
                    onPressed: () => _action('pause'),
                    icon: const Icon(Icons.pause),
                    label: const Text('Pause'),
                  ),
                if (paused)
                  FilledButton.icon(
                    onPressed: () => _action('resume'),
                    icon: const Icon(Icons.play_arrow),
                    label: const Text('Reprendre'),
                  ),
                if (!idle) ...[
                  const SizedBox(width: 12),
                  OutlinedButton.icon(
                    onPressed: () => _action('stop'),
                    icon: const Icon(Icons.stop),
                    label: const Text('Terminer'),
                  ),
                ],
              ],
            ),
            if (_message != null) ...[
              const SizedBox(height: 16),
              Text(_message!, textAlign: TextAlign.center),
            ],
            const Spacer(),
            if (_stats != null)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _stat('Aujourd\'hui', _fmt(_stats!['todaySeconds'])),
                      _stat('Séances', '${_stats!['sessionCount']}'),
                      _stat('Série', '${_stats!['currentStreak']} j'),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _stat(String label, String value) => Column(
        children: [
          Text(value,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          Text(label, style: const TextStyle(fontSize: 12)),
        ],
      );
}