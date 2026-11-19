import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

class Notifs {
  static final _plugin = FlutterLocalNotificationsPlugin();

  static const _idSession = 1;
  static const _idBreak = 2;
  static const _idReminder = 3;
  static const _idTest = 4;

  // Notifications seulement sur Android (l'app sur Windows/web les ignore)
  static bool get _ok =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'study_channel',
      'StudyApp',
      channelDescription: 'Fin de session, pauses et rappels',
      importance: Importance.high,
      priority: Priority.high,
    ),
  );

  static Future<void> init() async {
    if (!_ok) return;
    tzdata.initializeTimeZones();
    // Fuseau fixe pour l'instant (Tunisie, pas de changement d'heure)
    tz.setLocalLocation(tz.getLocation('Africa/Tunis'));

    await _plugin.initialize(const InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    ));

    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    await android?.requestNotificationsPermission();
  }

  static Future<void> _schedule(
      int id, String title, String body, tz.TZDateTime when) async {
    await _plugin.zonedSchedule(
      id,
      title,
      body,
      when,
      _details,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    );
  }

  static tz.TZDateTime _in(int seconds) =>
      tz.TZDateTime.now(tz.local).add(Duration(seconds: seconds));

  // --- Fin de session (Focus ou Pomodoro) ---
  static Future<void> scheduleSessionEnd(int seconds, bool pomodoro) async {
    if (!_ok || seconds < 1) return;
    await _schedule(
      _idSession,
      pomodoro ? 'Pomodoro terminé 🍅' : 'Objectif atteint 🎯',
      pomodoro
          ? 'Bravo ! Prends une pause de 5 minutes.'
          : 'Bravo, ouvre l\'app pour enregistrer ta séance.',
      _in(seconds),
    );
  }

  static Future<void> cancelSession() async {
    if (!_ok) return;
    await _plugin.cancel(_idSession);
  }

  // --- Fin de pause ---
  static Future<void> scheduleBreakEnd(int seconds) async {
    if (!_ok || seconds < 1) return;
    await _schedule(_idBreak, 'Pause terminée ⏰',
        'C\'est reparti pour une nouvelle session !', _in(seconds));
  }

  static Future<void> cancelBreak() async {
    if (!_ok) return;
    await _plugin.cancel(_idBreak);
  }

  // --- Rappel de série (20h00) ---
  static Future<bool> reminderEnabled() async {
    final p = await SharedPreferences.getInstance();
    return p.getBool('reminder') ?? true;
  }

  static Future<void> setReminderEnabled(bool on) async {
    final p = await SharedPreferences.getInstance();
    await p.setBool('reminder', on);
    if (!on && _ok) await _plugin.cancel(_idReminder);
  }

  // doneToday = l'objectif quotidien (10 min) est déjà atteint
  static Future<void> scheduleStreakReminder({required bool doneToday}) async {
    if (!_ok) return;
    if (!await reminderEnabled()) {
      await _plugin.cancel(_idReminder);
      return;
    }
    final now = tz.TZDateTime.now(tz.local);
    var when = tz.TZDateTime(tz.local, now.year, now.month, now.day, 20);
    if (doneToday || !when.isAfter(now)) {
      when = when.add(const Duration(days: 1));
    }
    await _schedule(
      _idReminder,
      'Garde ta série 🔥',
      'Étudie au moins 10 minutes aujourd\'hui pour ne pas la perdre.',
      when,
    );
  }

  // --- Test (5 secondes) ---
  static Future<void> test() async {
    if (!_ok) return;
    await _schedule(_idTest, 'Test StudyApp ✅',
        'Les notifications fonctionnent !', _in(5));
  }
}