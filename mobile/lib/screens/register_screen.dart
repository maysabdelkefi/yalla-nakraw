import 'package:flutter/material.dart';
import '../services/api.dart';
import 'home_shell.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});
  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _first = TextEditingController();
  final _last = TextEditingController();
  final _username = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _country = TextEditingController(text: 'TN');
  String? _error;
  bool _loading = false;

  Future<void> _submit() async {
    if (_first.text.trim().isEmpty ||
        _last.text.trim().isEmpty ||
        _username.text.trim().length < 3 ||
        !_email.text.contains('@') ||
        _password.text.length < 6) {
      setState(() => _error =
          'Remplis tous les champs (pseudo 3+ caractères, mot de passe 6+)');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    final err = await Api.register({
      'firstName': _first.text.trim(),
      'lastName': _last.text.trim(),
      'username': _username.text.trim(),
      'email': _email.text.trim(),
      'password': _password.text,
      'country': _country.text.trim(),
      'timeZone': 'Africa/Tunis',
    });
    if (!mounted) return;
    if (err == null) {
      Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => const HomeShell()),
          (_) => false);
    } else {
      setState(() {
        _error = err;
        _loading = false;
      });
    }
  }

  Widget _field(TextEditingController c, String label,
          {bool obscure = false, TextInputType? type}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          controller: c,
          obscureText: obscure,
          keyboardType: type,
          decoration: InputDecoration(
              labelText: label, border: const OutlineInputBorder()),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Créer un compte')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            _field(_first, 'Prénom'),
            _field(_last, 'Nom'),
            _field(_username, 'Pseudonyme'),
            _field(_email, 'Email', type: TextInputType.emailAddress),
            _field(_password, 'Mot de passe', obscure: true),
            _field(_country, 'Pays (ex : TN)'),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(_error!, style: const TextStyle(color: Colors.red)),
              ),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton(
                onPressed: _loading ? null : _submit,
                child: _loading
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Text('S\'inscrire'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}