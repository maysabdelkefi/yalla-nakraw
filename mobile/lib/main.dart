import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'screens/home_shell.dart';
import 'screens/login_screen.dart';
import 'services/api.dart';
import 'services/notifications.dart';

// Contrôleur global pour basculer le thème instantanément
final ValueNotifier<ThemeMode> themeNotifier = ValueNotifier(ThemeMode.system);

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Api.loadToken();
  await Notifs.init();

  final prefs = await SharedPreferences.getInstance();
  final savedTheme = prefs.getString('theme_mode');
  if (savedTheme == 'dark') {
    themeNotifier.value = ThemeMode.dark;
  } else if (savedTheme == 'light') {
    themeNotifier.value = ThemeMode.light;
  }

  runApp(const StudyApp());
}

class StudyApp extends StatelessWidget {
  const StudyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeNotifier,
      builder: (context, currentMode, _) {
        return MaterialApp(
          title: 'Nakraw',
          debugShowCheckedModeBanner: false,
          themeMode: currentMode,

          // ☀️ Thème Clair Bleu "Nakraw"
          theme: ThemeData(
            colorSchemeSeed: const Color(0xFF2563EB), // Beau bleu moderne
            useMaterial3: true,
            brightness: Brightness.light,
            appBarTheme: const AppBarTheme(
              centerTitle: false,
              elevation: 0,
            ),
          ),

          // 🌙 Thème Sombre Bleu Nuit "Nakraw"
          darkTheme: ThemeData(
            colorSchemeSeed: const Color(0xFF3B82F6),
            useMaterial3: true,
            brightness: Brightness.dark,
            scaffoldBackgroundColor: const Color(0xFF0F172A), // Bleu nuit élégant
          ),

        home: const LoginScreen(),        );
      },
    );
  }
}