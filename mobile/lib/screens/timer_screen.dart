import '../services/notifications.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/api.dart';
import 'gamification_screen.dart';
import 'login_screen.dart';
import 'planner_screen.dart';

class TimerScreen extends StatefulWidget {
  const TimerScreen({super.key});
  @override
  State<TimerScreen> createState() => _TimerScreenState();
}

class _TimerScreenState extends State<TimerScreen> {
  static const int _pomodoroWork = 25 * 60;
  static const int _pomodoroBreak = 5 * 60;

  // Modes : 0 = Focus, 1 = Pomodoro, 2 = Chrono
  int _selectedMode = 1;
  int _focusMinutes = 45;

  List<dynamic> _subjects = [];
  int? _subjectId;

  // Séance active : 0 = Running, 1 = Paused, null = aucune
  int? _status;
  int? _mode;
  int? _target;
  int _baseSeconds = 0;
  DateTime _baseTime = DateTime.now();
  int _display = 0;
  bool _finishing = false;

  bool _onBreak = false;
  DateTime _breakEnd = DateTime.now();
  int _breakLeft = 0;

  Timer? _ticker;
  String? _message;
  Map<String, dynamic>? _stats;
  Map<String, dynamic>? _gami;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    _restore();
    _loadStats();
    _loadSubjects();
    _loadGami();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  void _tick() {
    if (!mounted) return;
    if (_status == 0) {
      final extra = DateTime.now().difference(_baseTime).inSeconds;
      setState(() => _display = _baseSeconds + extra);
      if (_target != null && _display >= _target! && !_finishing) {
        _finishTarget();
      }
    } else if (_onBreak) {
      final left = _breakEnd.difference(DateTime.now()).inSeconds;
      if (left <= 0) {
        HapticFeedback.heavyImpact();
        setState(() {
          _onBreak = false;
          _breakLeft = 0;
        });
        _showDialog(
            'Pause terminée', 'C\'est reparti pour une nouvelle session !');
      } else {
        setState(() => _breakLeft = left);
      }
    }
  }

  void _applySession(Map<String, dynamic>? s) {
    setState(() {
      if (s == null || s['status'] == 2) {
        _status = null;
        _mode = null;
        _target = null;
        _display = 0;
        _baseSeconds = 0;
      } else {
        _status = s['status'];
        _mode = s['mode'];
        _target = s['targetSeconds'];
        _baseSeconds = s['elapsedSeconds'];
        _baseTime = DateTime.now();
        _display = _baseSeconds;
      }
    });
        if (s != null && s['status'] == 0 && s['targetSeconds'] != null) {
      final left = (s['targetSeconds'] as int) - (s['elapsedSeconds'] as int);
      Notifs.scheduleSessionEnd(left, s['mode'] == 1);
    } else {
      Notifs.cancelSession();
    }
  }

  Future<void> _restore() async {
    try {
      final r = await Api.get('/api/sessions/current');
      if (r.statusCode == 200) {
        _applySession(jsonDecode(r.body));
      } else if (r.statusCode == 401) {
        _logout();
      }
    } catch (_) {
      if (mounted) setState(() => _message = 'Serveur injoignable');
    }
  }

  Future<void> _loadStats() async {
    try {
      final r = await Api.get('/api/statistics/dashboard');
            if (r.statusCode == 200 && mounted) {
        setState(() => _stats = jsonDecode(r.body));
        Notifs.scheduleStreakReminder(
            doneToday: (_stats!['todaySeconds'] as int) >= 600);
      }
    } catch (_) {}
  }

  Future<void> _loadSubjects() async {
    try {
      final r = await Api.get('/api/subjects');
      if (r.statusCode == 200 && mounted) {
        setState(() => _subjects = jsonDecode(r.body));
      }
    } catch (_) {}
  }

  Future<void> _loadGami() async {
    try {
      final r = await Api.get('/api/gamification/me');
      if (r.statusCode == 200 && mounted) {
        setState(() => _gami = jsonDecode(r.body));
      }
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
          _loadGami();
          final badges = (data['newBadges'] as List?) ?? [];
          if (badges.isNotEmpty) _showBadges(badges);
        }
      } else {
        setState(() => _message = data['message'] ?? 'Erreur ${r.statusCode}');
      }
    } catch (_) {
      if (mounted) setState(() => _message = 'Serveur injoignable');
    }
  }

  void _start() {
    int? target;
    if (_selectedMode == 0) target = _focusMinutes * 60;
    if (_selectedMode == 1) target = _pomodoroWork;
    _action('start', {
      'mode': _selectedMode,
      if (target != null) 'targetSeconds': target,
      if (_subjectId != null) 'subjectId': _subjectId,
    });
  }

  Future<void> _finishTarget() async {
    _finishing = true;
    HapticFeedback.heavyImpact();
    final wasPomodoro = _mode == 1;
    await _action('stop');
    _finishing = false;
    if (!mounted) return;
    if (wasPomodoro) {
      Notifs.scheduleBreakEnd(_pomodoroBreak);
      setState(() {
        _onBreak = true;
        _breakEnd = DateTime.now().add(const Duration(seconds: _pomodoroBreak));
        _breakLeft = _pomodoroBreak;
      });
      _showDialog(
          'Session terminée !', 'Bravo ! Prends une pause de 5 minutes.');
    } else {
      _showDialog('Objectif atteint !', 'Bravo, ta séance est enregistrée.');
    }
  }

  void _showBadges(List badges) {
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Nouveau badge !'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: badges
              .map((b) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        Text(b['icon'], style: const TextStyle(fontSize: 36)),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(b['name'],
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold)),
                              Text(b['description']),
                              Text('+${b['xpReward']} XP',
                                  style: const TextStyle(color: Colors.green)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ))
              .toList(),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Super !'))
        ],
      ),
    );
  }

  void _showDialog(String title, String text) {
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(title),
        content: Text(text),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context), child: const Text('OK'))
        ],
      ),
    );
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

  String _fmtMs(int s) {
    final m = (s ~/ 60).toString().padLeft(2, '0');
    final sec = (s % 60).toString().padLeft(2, '0');
    return '$m:$sec';
  }

  Widget _levelCard() {
    final g = _gami!;
    final xp = g['xp'] as int;
    final start = g['levelStartXp'] as int;
    final next = g['nextLevelXp'] as int;
    final ratio = ((xp - start) / (next - start)).clamp(0.0, 1.0);
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () async {
          await Navigator.push(context,
              MaterialPageRoute(builder: (_) => const GamificationScreen()));
          _loadGami();
        },
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text('Niveau ${g['level']}',
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.bold)),
                  const Spacer(),
                  Text('$xp / $next XP', style: const TextStyle(fontSize: 12)),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(value: ratio, minHeight: 10),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final running = _status == 0;
    final paused = _status == 1;
    final idle = _status == null;

    String bigText;
    String subText;
    if (_onBreak) {
      bigText = _fmtMs(_breakLeft);
      subText = 'Pause';
    } else if (!idle && _target != null) {
      final remaining = (_target! - _display).clamp(0, _target!);
      bigText = _fmt(remaining);
      subText = running ? 'Temps restant' : 'En pause';
    } else {
      bigText = _fmt(_display);
      subText = idle ? 'Prêt à étudier' : (running ? 'En étude...' : 'En pause');
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Timer'),
        actions: [
          IconButton(
            tooltip: 'Badges et classement',
            icon: const Icon(Icons.military_tech_outlined),
            onPressed: () async {
              await Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const GamificationScreen()));
              _loadGami();
            },
          ),
          IconButton(onPressed: _logout, icon: const Icon(Icons.logout)),
          IconButton(
  tooltip: 'Planificateur',
  icon: const Icon(Icons.calendar_month_outlined),
  onPressed: () => Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => const PlannerScreen()),
  ),
),
],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            if (idle && !_onBreak) ...[
              SegmentedButton<int>(
                segments: const [
                  ButtonSegment(value: 0, label: Text('Focus')),
                  ButtonSegment(value: 1, label: Text('Pomodoro')),
                  ButtonSegment(value: 2, label: Text('Chrono')),
                ],
                selected: {_selectedMode},
                onSelectionChanged: (s) =>
                    setState(() => _selectedMode = s.first),
              ),
              const SizedBox(height: 16),
              if (_selectedMode == 0)
                Wrap(
                  spacing: 8,
                  children: [15, 30, 45, 60, 90]
                      .map((m) => ChoiceChip(
                            label: Text('$m min'),
                            selected: _focusMinutes == m,
                            onSelected: (_) =>
                                setState(() => _focusMinutes = m),
                          ))
                      .toList(),
                ),
              if (_selectedMode == 1)
                const Text('25 min de travail, puis 5 min de pause'),
              if (_selectedMode == 2)
                const Text('Chronomètre libre, sans durée cible'),
              const SizedBox(height: 16),
              DropdownButtonFormField<int?>(
                value: _subjectId,
                decoration: const InputDecoration(
                    labelText: 'Matière', border: OutlineInputBorder()),
                items: [
                  const DropdownMenuItem<int?>(
                      value: null, child: Text('Aucune')),
                  ..._subjects.map((s) => DropdownMenuItem<int?>(
                      value: s['id'] as int, child: Text(s['name']))),
                ],
                onChanged: (v) => setState(() => _subjectId = v),
              ),
            ],
            const SizedBox(height: 32),
            Text(bigText,
                style: const TextStyle(
                    fontSize: 64,
                    fontWeight: FontWeight.w300,
                    fontFeatures: [FontFeature.tabularFigures()])),
            const SizedBox(height: 8),
            Text(subText),
            const SizedBox(height: 32),
            if (_onBreak)
              OutlinedButton.icon(
                onPressed: () {
                    Notifs.cancelBreak();
                    setState(() {
                    _onBreak = false;
                    _breakLeft = 0;
  });
},
                icon: const Icon(Icons.skip_next),
                label: const Text('Passer la pause'),
              )
            else
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (idle)
                    FilledButton.icon(
                      onPressed: _start,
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
            const SizedBox(height: 32),
            if (_gami != null) _levelCard(),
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