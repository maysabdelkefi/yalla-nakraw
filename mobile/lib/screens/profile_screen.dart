import 'dart:convert';
import 'package:flutter/material.dart';
import '../services/api.dart';
import 'login_screen.dart';
import '../services/notifications.dart';
import 'subjects_screen.dart';
import 'planner_screen.dart';
import '../main.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _first = TextEditingController();
  final _last = TextEditingController();
  final _username = TextEditingController();
  final _country = TextEditingController();
  String _email = '';
  bool _loading = true;
  bool _saving = false;
  String? _message;
  bool _isError = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await Api.get('/api/users/profile');
      if (r.statusCode == 200) {
        final u = jsonDecode(r.body);
        _first.text = u['firstName'] ?? '';
        _last.text = u['lastName'] ?? '';
        _username.text = u['username'] ?? '';
        _country.text = u['country'] ?? '';
        _email = u['email'] ?? '';
      } else if (r.statusCode == 401) {
        _goLogin();
        return;
      }
    } catch (_) {
      _message = 'Serveur injoignable';
      _isError = true;
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _message = null;
    });
    try {
      final r = await Api.put('/api/users/profile', {
        'firstName': _first.text.trim(),
        'lastName': _last.text.trim(),
        'username': _username.text.trim(),
        'country': _country.text.trim(),
      });
      if (r.statusCode == 200) {
        _message = 'Profil enregistré';
        _isError = false;
      } else {
        final b = jsonDecode(r.body);
        _message = (b is Map && b['message'] != null)
            ? b['message']
            : 'Données invalides (pseudo : 3 caractères minimum)';
        _isError = true;
      }
    } catch (_) {
      _message = 'Serveur injoignable';
      _isError = true;
    }
    if (mounted) setState(() => _saving = false);
  }

  void _goLogin() {
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (_) => false);
  }

  Future<void> _logout() async {
    await Api.saveToken(null);
    _goLogin();
  }

  Future<void> _deleteAccount() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Supprimer le compte ?'),
        content: const Text(
            'Toutes tes séances et matières seront supprimées définitivement.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Annuler')),
          FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Colors.red),
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Supprimer')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      final r = await Api.delete('/api/users/profile');
      if (r.statusCode == 204 || r.statusCode == 200) {
        await Api.saveToken(null);
        _goLogin();
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _message = 'Serveur injoignable';
          _isError = true;
        });
      }
    }
  }

  Widget _field(TextEditingController c, String label) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          controller: c,
          decoration: InputDecoration(
              labelText: label, border: const OutlineInputBorder()),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Profil')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  const CircleAvatar(
                      radius: 40, child: Icon(Icons.person, size: 40)),
                  const SizedBox(height: 8),
                  Text(_email, style: const TextStyle(color: Colors.grey)),
                  const SizedBox(height: 24),
                  // 👉 AJOUT DU PLANIFICATEUR ICI :
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.event_note_outlined),
                    title: const Text('Planificateur d\'étude'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const PlannerScreen())),
                  ),
                  const Divider(),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.book_outlined),
                    title: const Text('Mes matières'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const SubjectsScreen(),
                      ),
                    ),
                  ),
                  const Divider(),
                  _field(_first, 'Prénom'),
                  _field(_last, 'Nom'),
                  _field(_username, 'Pseudonyme'),
                  _field(_country, 'Pays'),
                  if (_message != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(_message!,
                          style: TextStyle(
                              color: _isError ? Colors.red : Colors.green)),
                    ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    secondary: Icon(
                      themeNotifier.value == ThemeMode.dark
                          ? Icons.dark_mode
                          : Icons.light_mode,
                    ),
                    title: const Text('Mode sombre'),
                    subtitle: const Text('Thème reposant pour les yeux'),
                    value: themeNotifier.value == ThemeMode.dark,
                    onChanged: (isDark) async {
                      themeNotifier.value =
                          isDark ? ThemeMode.dark : ThemeMode.light;
                      final prefs = await SharedPreferences.getInstance();
                      await prefs.setString(
                          'theme_mode', isDark ? 'dark' : 'light');
                      setState(() {});
                    },
                  ),
                  const Divider(),
                  TextButton(
                    onPressed: Notifs.test,
                    child: const Text('Tester la notification (5 s)'),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: FilledButton(
                      onPressed: _saving ? null : _save,
                      child: const Text('Enregistrer'),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: OutlinedButton.icon(
                      onPressed: _logout,
                      icon: const Icon(Icons.logout),
                      label: const Text('Se déconnecter'),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextButton(
                    onPressed: _deleteAccount,
                    child: const Text('Supprimer mon compte',
                        style: TextStyle(color: Colors.red)),
                  ),
                ],
              ),
            ),
    );
  }
}