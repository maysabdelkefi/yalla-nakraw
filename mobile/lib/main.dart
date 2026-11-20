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
          title: 'StudyApp',
          debugShowCheckedModeBanner: false,
          themeMode: currentMode,

          // ☀️ Thème clair
          theme: ThemeData(
            colorSchemeSeed: const Color(0xFF4F46E5),
            useMaterial3: true,
            brightness: Brightness.light,
          ),

          // 🌙 Thème sombre
          darkTheme: ThemeData(
            colorSchemeSeed: const Color(0xFF4F46E5),
            useMaterial3: true,
            brightness: Brightness.dark,
            scaffoldBackgroundColor: const Color(0xFF121212),
          ),

          home: Api.token == null ? const LoginScreen() : const HomeShell(),
        );
      },
    );
  }
}