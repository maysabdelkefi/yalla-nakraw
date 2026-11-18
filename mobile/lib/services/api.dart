import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class Api {
  // 10.0.2.2 = ton PC vu depuis l'émulateur Android
  static const String baseUrl = 'http://10.0.2.2:5147';

  static String? token;

  static Future<void> loadToken() async {
    final p = await SharedPreferences.getInstance();
    token = p.getString('token');
  }

  static Future<void> saveToken(String? t) async {
    final p = await SharedPreferences.getInstance();
    token = t;
    if (t == null) {
      await p.remove('token');
    } else {
      await p.setString('token', t);
    }
  }

  static Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      };

  static Future<http.Response> post(String path, [Map<String, dynamic>? body]) =>
      http.post(Uri.parse('$baseUrl$path'),
          headers: _headers, body: jsonEncode(body ?? {}));

  static Future<http.Response> get(String path) =>
      http.get(Uri.parse('$baseUrl$path'), headers: _headers);

  // Retourne null si OK, sinon le message d'erreur
  static Future<String?> login(String email, String password) async {
    try {
      final r = await post('/api/auth/login',
          {'email': email, 'password': password});
      if (r.statusCode == 200) {
        await saveToken(jsonDecode(r.body)['token']);
        return null;
      }
      return jsonDecode(r.body)['message'] ?? 'Erreur ${r.statusCode}';
    } catch (e) {
      return 'Impossible de joindre le serveur';
    }
  }
}