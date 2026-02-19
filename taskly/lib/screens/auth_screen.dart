import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import 'package:taskly/screens/home_page.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _isLogin = true;
  bool _loading = false;
  String? _msg;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _loading = true;
      _msg = null;
    });

    try {
      final email = _email.text.trim();
      final pass = _password.text;

      if (email.isEmpty || pass.isEmpty) {
        throw Exception("Email y password son obligatorios.");
      }

      if (_isLogin) {
        // 1) Login
        await AuthService.login(email: email, password: pass);

        // 2) Obtener info del usuario (opcional pero útil)
        final me = await AuthService.me();

        // 3) Navegar a Home
        if (!mounted) return;
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => HomePage(email: (me["email"] ?? email).toString()),
          ),
        );
      } else {
        // Register
        await AuthService.register(email: email, password: pass);

        setState(() {
          _msg = "✅ Usuario registrado. Ahora inicia sesión.";
          _isLogin = true;
        });
      }
    } catch (e) {
      setState(() => _msg = "❌ ${e.toString().replaceAll("Exception:", "").trim()}");
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _logout() async {
    await AuthService.logout();
    setState(() => _msg = "✅ Token borrado (logout).");
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_isLogin ? "Login" : "Register")),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            TextField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: "Email"),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _password,
              obscureText: true,
              decoration: const InputDecoration(labelText: "Password"),
            ),
            const SizedBox(height: 16),

            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _loading ? null : _submit,
                child: Text(_loading
                    ? "Cargando..."
                    : (_isLogin ? "Iniciar sesión" : "Registrar")),
              ),
            ),

            TextButton(
              onPressed: _loading
                  ? null
                  : () => setState(() {
                        _isLogin = !_isLogin;
                        _msg = null;
                      }),
              child: Text(_isLogin
                  ? "¿No tienes cuenta? Regístrate"
                  : "Ya tengo cuenta (Login)"),
            ),

            const SizedBox(height: 8),

            OutlinedButton(
              onPressed: _loading ? null : _logout,
              child: const Text("Logout (borrar token)"),
            ),

            const SizedBox(height: 12),

            if (_msg != null)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.black12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(_msg!),
              ),
          ],
        ),
      ),
    );
  }
}
