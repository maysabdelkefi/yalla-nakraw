import 'dart:async';
import 'dart:convert';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:audioplayers/audioplayers.dart';
import '../services/api.dart';
import '../services/notifications.dart';
import 'gamification_screen.dart';
import 'login_screen.dart';
import 'planner_screen.dart';
import 'rooms_screen.dart';

class TimerScreen extends StatefulWidget {
  const TimerScreen({super.key});

  @override
  State<TimerScreen> createState() => _TimerScreenState();
}

class _TimerScreenState extends State<TimerScreen> {
  static const int _pomodoroWork = 25 * 60;
  static const int _pomodoroBreak = 5 * 60;

  int _selectedMode = 1; // 0: Focus, 1: Pomodoro, 2: Chrono
  int _focusMinutes = 25;

  final AudioPlayer _audioPlayer = AudioPlayer();
  String _selectedAmbiance = 'Classique';

  static const Map<String, String> _ambianceUrls = {
    'Café': 'https://assets.mixkit.co/active_storage/sfx/2437/2437-preview.mp3',
    'Fenêtre sous la pluie': 'https://assets.mixkit.co/active_storage/sfx/1255/1255-preview.mp3',
    'Forêt': 'https://assets.mixkit.co/active_storage/sfx/1212/1212-preview.mp3',
  };

  List<dynamic> _subjects = [];
  int? _subjectId;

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
    _audioPlayer.stop();
    _audioPlayer.dispose();
    super.dispose();
  }

  Future<void> _playAmbiance(String sound) async {
    setState(() => _selectedAmbiance = sound);
    try {
      if (sound == 'Classique' || !_ambianceUrls.containsKey(sound)) {
        await _audioPlayer.stop();
      } else {
        await _audioPlayer.stop();
        await _audioPlayer.setReleaseMode(ReleaseMode.loop);
        await _audioPlayer.setVolume(0.85);
        await _audioPlayer.play(UrlSource(_ambianceUrls[sound]!));
      }
    } catch (e) {
      debugPrint('Erreur audio : $e');
    }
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
        Notifs.cancelBreak();
        setState(() {
          _onBreak = false;
          _breakLeft = 0;
        });
        _showDialog('Pause terminée 🎉', 'C\'est reparti pour une nouvelle session !');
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
      _showDialog('Session terminée ! 🎉', 'Bravo ! Prends une pause de 5 minutes.');
    } else {
      _showDialog('Objectif atteint ! 🏆', 'Bravo, ta séance est enregistrée.');
    }
  }

  void _showBadges(List badges) {
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text('Nouveau badge débloqué ! 🏆', style: TextStyle(fontWeight: FontWeight.bold)),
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
                              Text(b['name'], style: const TextStyle(fontWeight: FontWeight.bold)),
                              Text(b['description']),
                              Text('+${b['xpReward']} XP', style: const TextStyle(color: Color(0xFF2563EB), fontWeight: FontWeight.bold)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ))
              .toList(),
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(context),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF2563EB),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            child: const Text('Génial !', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          )
        ],
      ),
    );
  }

  void _showDialog(String title, String text) {
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        content: Text(text),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('OK'))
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

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // Palette dynamique Mode Clair / Mode Sombre
    final bgColor = isDark ? const Color(0xFF0F172A) : const Color(0xFFF6F8FD);
    final cardColor = isDark ? const Color(0xFF1E293B) : Colors.white;
    final borderColor = isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
    final textPrimary = isDark ? Colors.white : const Color(0xFF0F172A);
    final textSecondary = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final accentBlue = isDark ? const Color(0xFF3B82F6) : const Color(0xFF2563EB);

    final running = _status == 0;
    final paused = _status == 1;
    final idle = _status == null;

    String bigText;
    String subText;
    double progress = 0.0;

    if (_onBreak) {
      bigText = _fmtMs(_breakLeft);
      subText = 'Pause détente ☕';
      progress = (_breakLeft / _pomodoroBreak).clamp(0.0, 1.0);
    } else if (!idle && _target != null) {
      final remaining = (_target! - _display).clamp(0, _target!);
      bigText = _fmtMs(remaining);
      subText = running ? 'Concentration maximale 🎯' : 'Session en pause';
      progress = (_target! > 0) ? (remaining / _target!).clamp(0.0, 1.0) : 0.0;
    } else if (!idle && _selectedMode == 2) {
      bigText = _fmt(_display);
      subText = 'Chronomètre libre';
      progress = 1.0;
    } else {
      if (_selectedMode == 1) {
        bigText = '25:00';
      } else if (_selectedMode == 0) {
        bigText = '${_focusMinutes.toString().padLeft(2, '0')}:00';
      } else {
        bigText = '00:00';
      }
      subText = 'Prêt à étudier ?';
      progress = 1.0;
    }

    String startLabel;
    if (_selectedMode == 1) {
      startLabel = 'Démarrer Pomodoro (25 min)';
    } else if (_selectedMode == 0) {
      startLabel = 'Démarrer Focus ($_focusMinutes min)';
    } else {
      startLabel = 'Lancer le Chronomètre';
    }

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [accentBlue, const Color(0xFF1D4ED8)],
                ),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.auto_stories_rounded, color: Colors.white, size: 20),
            ),
            const SizedBox(width: 10),
            Text(
              'Yalla Nakraw',
              style: TextStyle(
                color: textPrimary,
                fontWeight: FontWeight.w900,
                fontSize: 22,
                letterSpacing: -0.5,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Salles en direct',
            icon: Icon(Icons.groups_rounded, color: accentBlue),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const RoomsScreen())),
          ),
          IconButton(
            tooltip: 'Planning d\'étude',
            icon: Icon(Icons.calendar_month_rounded, color: accentBlue),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PlannerScreen())),
          ),
          IconButton(
            tooltip: 'Déconnexion',
            icon: Icon(Icons.logout_rounded, color: textSecondary),
            onPressed: _logout,
          ),
        ],
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        child: Column(
          children: [
            // 1. Bulle mascotte réactive
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: isDark
                      ? [const Color(0xFF1E293B), const Color(0xFF0F172A)]
                      : [const Color(0xFFEFF6FF), const Color(0xFFDBEAFE)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: isDark ? const Color(0xFF334155) : const Color(0xFFBFDBFE),
                  width: 1.2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: isDark ? Colors.black26 : accentBlue.withOpacity(0.06),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF334155) : Colors.white,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: isDark ? Colors.black38 : accentBlue.withOpacity(0.12),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    alignment: Alignment.center,
                    child: const Text('⏰', style: TextStyle(fontSize: 24)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _onBreak
                              ? 'Pause bien méritée Mays ! ☕'
                              : (running
                                  ? 'Reste focus, tu gères ! 🔥'
                                  : 'Aslema Mays ! Prête à exceller ? ✨'),
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                            color: isDark ? const Color(0xFF93C5FD) : const Color(0xFF1E3A8A),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _onBreak
                              ? 'Détends-toi un instant avant le prochain round.'
                              : (running
                                  ? 'Chaque minute d\'étude te rapproche du succès.'
                                  : '+50 XP à gagner sur cette séance d\'étude !'),
                          style: TextStyle(
                            fontSize: 12,
                            color: isDark ? const Color(0xFF60A5FA) : const Color(0xFF2563EB),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // 2. Sélecteur de Mode
            if (idle && !_onBreak)
              Container(
                decoration: BoxDecoration(
                  color: cardColor,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: borderColor),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(isDark ? 0.2 : 0.04),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                padding: const EdgeInsets.all(5),
                child: Row(
                  children: [
                    _proModeTab(0, '⏳ Focus', isDark, accentBlue, textSecondary),
                    _proModeTab(1, '🍅 Pomodoro', isDark, accentBlue, textSecondary),
                    _proModeTab(2, '⏱️ Chrono', isDark, accentBlue, textSecondary),
                  ],
                ),
              ),
            const SizedBox(height: 20),

            // 3. Cadran Minuteur Flottant
            Center(
              child: Container(
                width: 235,
                height: 235,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: cardColor,
                  boxShadow: [
                    BoxShadow(
                      color: isDark ? Colors.black38 : accentBlue.withOpacity(0.12),
                      blurRadius: 28,
                      offset: const Offset(0, 10),
                    ),
                    BoxShadow(
                      color: Colors.black.withOpacity(0.04),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox(
                      width: 215,
                      height: 215,
                      child: CircularProgressIndicator(
                        value: progress,
                        strokeWidth: 10,
                        backgroundColor: isDark ? const Color(0xFF334155) : const Color(0xFFEEF2FF),
                        valueColor: AlwaysStoppedAnimation<Color>(
                          _onBreak ? const Color(0xFF10B981) : accentBlue,
                        ),
                        strokeCap: StrokeCap.round,
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: isDark ? const Color(0xFF334155) : const Color(0xFFEEF2FF),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            _onBreak ? 'EN PAUSE' : (_selectedMode == 1 ? 'POMODORO' : (_selectedMode == 0 ? 'FOCUS' : 'CHRONO')),
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.2,
                              color: accentBlue,
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          bigText,
                          style: TextStyle(
                            fontSize: 48,
                            fontWeight: FontWeight.w900,
                            color: textPrimary,
                            letterSpacing: -1.5,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.shield_outlined, size: 12, color: _onBreak ? const Color(0xFF10B981) : accentBlue),
                            const SizedBox(width: 4),
                            Text(
                              subText,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: _onBreak ? const Color(0xFF10B981) : textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 22),

            // 4. Bouton Démarrer
            if (_onBreak)
              ElevatedButton.icon(
                onPressed: () {
                  Notifs.cancelBreak();
                  setState(() {
                    _onBreak = false;
                    _breakLeft = 0;
                  });
                },
                icon: const Icon(Icons.skip_next_rounded, size: 24),
                label: const Text('Passer la pause', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF10B981),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
                  elevation: 4,
                ),
              )
            else
              Row(
                children: [
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: idle
                              ? [const Color(0xFF2563EB), const Color(0xFF1D4ED8)]
                              : (running
                                  ? [const Color(0xFFF59E0B), const Color(0xFFD97706)]
                                  : [const Color(0xFF2563EB), const Color(0xFF1D4ED8)]),
                        ),
                        borderRadius: BorderRadius.circular(22),
                        boxShadow: [
                          BoxShadow(
                            color: (running ? const Color(0xFFF59E0B) : const Color(0xFF2563EB)).withOpacity(0.35),
                            blurRadius: 14,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: ElevatedButton.icon(
                        onPressed: idle ? _start : (running ? () => _action('pause') : () => _action('resume')),
                        icon: Icon(
                          idle ? Icons.play_arrow_rounded : (running ? Icons.pause_rounded : Icons.play_arrow_rounded),
                          size: 28,
                        ),
                        label: Text(
                          idle ? startLabel : (running ? 'Mettre en pause' : 'Reprendre la session'),
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, letterSpacing: -0.2),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.transparent,
                          foregroundColor: Colors.white,
                          shadowColor: Colors.transparent,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
                        ),
                      ),
                    ),
                  ),
                  if (!idle) ...[
                    const SizedBox(width: 12),
                    Container(
                      decoration: BoxDecoration(
                        color: cardColor,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: Colors.red.shade300),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.red.withOpacity(0.08),
                            blurRadius: 8,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: IconButton(
                        icon: Icon(Icons.stop_rounded, color: Colors.red.shade500, size: 28),
                        tooltip: 'Terminer',
                        onPressed: () => _action('stop'),
                      ),
                    ),
                  ],
                ],
              ),
            const SizedBox(height: 16),

            // 5. Puces de durée rapide
            if (idle && _selectedMode != 2 && !_onBreak)
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [15, 25, 45, 60].map((m) {
                  final isSelected = (_selectedMode == 1 && m == 25) || (_selectedMode == 0 && _focusMinutes == m);
                  return GestureDetector(
                    onTap: () {
                      setState(() {
                        if (m == 25) {
                          _selectedMode = 1;
                        } else {
                          _selectedMode = 0;
                          _focusMinutes = m;
                        }
                      });
                    },
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 5),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        color: isSelected ? accentBlue : cardColor,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: isSelected ? accentBlue : borderColor,
                        ),
                        boxShadow: isSelected
                            ? [
                                BoxShadow(
                                  color: accentBlue.withOpacity(0.25),
                                  blurRadius: 6,
                                  offset: const Offset(0, 2),
                                )
                              ]
                            : null,
                      ),
                      child: Text(
                        '$m min',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                          color: isSelected ? Colors.white : textSecondary,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            const SizedBox(height: 22),

            // 6. Section Ambiances sonores
            if (idle && !_onBreak) ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Icon(Icons.headphones_rounded, size: 18, color: accentBlue),
                      const SizedBox(width: 8),
                      Text(
                        'Ambiance sonore',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: textPrimary),
                      ),
                    ],
                  ),
                  if (_selectedAmbiance != 'Classique')
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: accentBlue.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.graphic_eq_rounded, size: 14, color: accentBlue),
                          const SizedBox(width: 4),
                          Text('En lecture', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: accentBlue)),
                        ],
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),

              GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 1.45,
                children: [
                  _sceneCard(
                    title: 'Classique',
                    subtitle: 'Silencieux',
                    cardColor: cardColor,
                    borderColor: borderColor,
                    accentBlue: accentBlue,
                    textPrimary: textPrimary,
                    textSecondary: textSecondary,
                    gradientColors: isDark
                        ? [const Color(0xFF334155), const Color(0xFF1E293B)]
                        : [const Color(0xFFF1F5F9), const Color(0xFFE2E8F0)],
                    iconWidget: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: accentBlue, width: 3),
                      ),
                    ),
                  ),
                  _sceneCard(
                    title: 'Café',
                    subtitle: 'Coffee shop doux',
                    cardColor: cardColor,
                    borderColor: borderColor,
                    accentBlue: accentBlue,
                    textPrimary: textPrimary,
                    textSecondary: textSecondary,
                    gradientColors: isDark
                        ? [const Color(0xFF451A03), const Color(0xFF291002)]
                        : [const Color(0xFFFFFBEB), const Color(0xFFFEF3C7)],
                    iconWidget: const Text('☕', style: TextStyle(fontSize: 32)),
                  ),
                  _sceneCard(
                    title: 'Fenêtre sous la pluie',
                    subtitle: 'Pluie apaisante',
                    cardColor: cardColor,
                    borderColor: borderColor,
                    accentBlue: accentBlue,
                    textPrimary: textPrimary,
                    textSecondary: textSecondary,
                    gradientColors: isDark
                        ? [const Color(0xFF1E293B), const Color(0xFF0F172A)]
                        : [const Color(0xFFEFF6FF), const Color(0xFFDBEAFE)],
                    iconWidget: const Text('🌧️', style: TextStyle(fontSize: 32)),
                  ),
                  _sceneCard(
                    title: 'Forêt',
                    subtitle: 'Nature & oiseaux',
                    cardColor: cardColor,
                    borderColor: borderColor,
                    accentBlue: accentBlue,
                    textPrimary: textPrimary,
                    textSecondary: textSecondary,
                    gradientColors: isDark
                        ? [const Color(0xFF064E3B), const Color(0xFF022C22)]
                        : [const Color(0xFFECFDF5), const Color(0xFFD1FAE5)],
                    iconWidget: const Text('🌲', style: TextStyle(fontSize: 32)),
                  ),
                ],
              ),
              const SizedBox(height: 20),
            ],

            // 7. Sélecteur de Matière
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: borderColor),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(isDark ? 0.2 : 0.02),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<int?>(
                  dropdownColor: cardColor,
                  value: _subjectId,
                  isExpanded: true,
                  hint: Row(
                    children: [
                      Icon(Icons.book_outlined, color: accentBlue, size: 20),
                      const SizedBox(width: 10),
                      Text('Associer une matière à étudier', style: TextStyle(color: textSecondary, fontWeight: FontWeight.w500)),
                    ],
                  ),
                  items: [
                    DropdownMenuItem<int?>(
                      value: null,
                      child: Text('Aucune matière spécifique', style: TextStyle(color: textPrimary)),
                    ),
                    ..._subjects.map((s) => DropdownMenuItem<int?>(
                          value: s['id'] as int,
                          child: Text(s['name'] ?? '', style: TextStyle(color: textPrimary)),
                        )),
                  ],
                  onChanged: (v) => setState(() => _subjectId = v),
                ),
              ),
            ),
            const SizedBox(height: 18),

            // Message de fin de session
            if (_message != null) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1E293B) : const Color(0xFFEEF2FF),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFBFDBFE)),
                ),
                child: Text(
                  _message!,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: isDark ? const Color(0xFF93C5FD) : const Color(0xFF1E3A8A), fontWeight: FontWeight.bold),
                ),
              ),
              const SizedBox(height: 16),
            ],

            // 8. Statistiques du jour
            if (_stats != null)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
                decoration: BoxDecoration(
                  color: cardColor,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: borderColor),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(isDark ? 0.2 : 0.03),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _statItem('Aujourd\'hui', _fmt(_stats!['todaySeconds'] ?? 0), Icons.timer_outlined, textPrimary, textSecondary, accentBlue),
                    Container(height: 32, width: 1, color: borderColor),
                    _statItem('Séances', '${_stats!['sessionCount'] ?? 0}', Icons.done_all_rounded, textPrimary, textSecondary, accentBlue),
                    Container(height: 32, width: 1, color: borderColor),
                    _statItem('Série', '${_stats!['currentStreak'] ?? 0} j', Icons.local_fire_department_rounded, textPrimary, textSecondary, accentBlue, isFire: true),
                  ],
                ),
              ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _sceneCard({
    required String title,
    required String subtitle,
    required Color cardColor,
    required Color borderColor,
    required Color accentBlue,
    required Color textPrimary,
    required Color textSecondary,
    required List<Color> gradientColors,
    required Widget iconWidget,
  }) {
    final isSelected = _selectedAmbiance == title;
    return GestureDetector(
      onTap: () => _playAmbiance(title),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? accentBlue : borderColor,
            width: isSelected ? 2.5 : 1,
          ),
          boxShadow: [
            BoxShadow(
              color: isSelected ? accentBlue.withOpacity(0.18) : Colors.black.withOpacity(0.02),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: gradientColors),
                borderRadius: BorderRadius.circular(16),
              ),
              alignment: Alignment.center,
              child: iconWidget,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                      color: isSelected ? accentBlue : textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 10, color: textSecondary),
                  ),
                ],
              ),
            ),
            if (isSelected)
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: accentBlue,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.check, size: 12, color: Colors.white),
              ),
          ],
        ),
      ),
    );
  }

  Widget _proModeTab(int mode, String label, bool isDark, Color accentBlue, Color textSecondary) {
    final isSelected = _selectedMode == mode;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _selectedMode = mode),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: isSelected ? accentBlue : Colors.transparent,
            borderRadius: BorderRadius.circular(14),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: accentBlue.withOpacity(0.28),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: isSelected ? Colors.white : textSecondary,
            ),
          ),
        ),
      ),
    );
  }

  Widget _statItem(String label, String value, IconData icon, Color textPrimary, Color textSecondary, Color accentBlue, {bool isFire = false}) => Column(
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: isFire ? Colors.orange : accentBlue),
              const SizedBox(width: 4),
              Text(
                value,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: isFire ? Colors.orange.shade400 : textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(label, style: TextStyle(fontSize: 11, color: textSecondary)),
        ],
      );
}