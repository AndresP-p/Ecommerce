import 'package:ecommerce_mobile/shared/presentation/input_rules.dart';
import 'package:flutter/material.dart';

import '../../application/session.dart';

typedef LoginAction = Future<Session> Function(String email, String password);

class LoginPage extends StatefulWidget {
  const LoginPage({
    super.key,
    required this.login,
    this.register,
    this.onAuthenticated,
  });
  final LoginAction login;
  final Future<void> Function(Session)? onAuthenticated;
  final Future<void> Function(String, String, String)? register;
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _name = TextEditingController();
  final _surname = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  bool _creating = false;
  bool _showPassword = false;
  String? _notice;
  String? _emailError;
  String? _passwordError;
  String? _error;

  @override
  void initState() {
    super.initState();
    for (final field in [_name, _surname, _email, _password]) {
      field.addListener(_refreshSubmit);
    }
  }

  void _refreshSubmit() {
    if (mounted) setState(() {});
  }

  /// El botón principal solo se habilita cuando los campos obligatorios están completos.
  bool get _canSubmit {
    final emailReady = _email.text.trim().contains('@');
    final passwordReady = _password.text.length >= (_creating ? 12 : 1);
    final nameReady =
        !_creating ||
        (_name.text.trim().isNotEmpty && _surname.text.trim().isNotEmpty);
    return !_busy && emailReady && passwordReady && nameReady;
  }

  @override
  void dispose() {
    _name.dispose();
    _surname.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final first = _name.text.trim();
    final last = _surname.text.trim();
    final name = '$first $last';
    final validName = RegExp(
      r"^\p{L}[\p{L}\p{M}]*(?:[ '\-]\p{L}[\p{L}\p{M}]*)*$",
      unicode: true,
    );
    if (_creating &&
        (!validName.hasMatch(first) ||
            !validName.hasMatch(last) ||
            name.length > 120)) {
      setState(
        () => _error = 'Escribe un nombre y un apellido válidos de hasta 120 caracteres en conjunto.',
      );
      return;
    }
    final email = _email.text.trim();
    final emailError = email.isEmpty
        ? 'Escribe tu correo electrónico.'
        : !email.contains('@') || email.length > 254
        ? 'Revisa tu correo. Por ejemplo: nombre@dominio.com.'
        : null;
    final passwordError = _password.text.isEmpty
        ? 'Escribe tu contraseña.'
        : _password.text.length > 128
        ? 'La contraseña puede tener hasta 128 caracteres.'
        : _creating && _password.text.length < 12
        ? 'Usa al menos 12 caracteres.'
        : null;
    setState(() {
      _emailError = emailError;
      _passwordError = passwordError;
      _error = null;
    });
    if (emailError != null || passwordError != null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (_creating) {
        await widget.register!(email, _password.text, name);
        if (!mounted) return;
        _password.clear();
        setState(() {
          _creating = false;
          _showPassword = false;
          _notice = 'Cuenta creada. Ya puedes iniciar sesión.';
        });
        return;
      }
      final session = await widget.login(email, _password.text);
      if (!mounted) return;
      final authenticated = widget.onAuthenticated;
      if (authenticated == null) {
        Navigator.of(context).pop(session);
      } else {
        await authenticated(session);
      }
    } on AuthFailure catch (error) {
      if (!mounted) return;
      setState(() {
        _error = switch (error.kind) {
          AuthFailureKind.rejected =>
            _creating
                ? 'No se pudo crear la cuenta. Revisa los datos o inicia sesión si ya tienes cuenta.'
                : 'Correo o contraseña incorrectos.',
          AuthFailureKind.throttled =>
            'Demasiados intentos. Espera antes de volver a intentar.',
          AuthFailureKind.unavailable =>
            'No pudimos conectar. Inténtalo nuevamente.',
        };
      });
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Acceder a tu cuenta')),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.all(24),
            children: [
              Text(
                _creating ? 'Crea tu cuenta' : 'Inicia sesión para continuar',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 24),
              if (_creating)
                TextField(
                  controller: _name,
                  inputFormatters: InputRules.name,
                  maxLength: 120,
                  enabled: !_busy,
                  autofillHints: const [AutofillHints.givenName],
                  decoration: const InputDecoration(labelText: 'Nombre'),
                ),
              if (_creating)
                TextField(
                  controller: _surname,
                  inputFormatters: InputRules.name,
                  maxLength: 120,
                  enabled: !_busy,
                  autofillHints: const [AutofillHints.familyName],
                  decoration: const InputDecoration(labelText: 'Apellido'),
                ),
              TextField(
                key: const Key('email'),
                controller: _email,
                inputFormatters: InputRules.email,
                maxLength: 254,
                enabled: !_busy,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.username],
                onChanged: (_) {
                  if (_emailError != null) setState(() => _emailError = null);
                },
                decoration: InputDecoration(
                  labelText: 'Correo electrónico',
                  errorText: _emailError,
                  errorMaxLines: 3,
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                key: const Key('password'),
                controller: _password,
                inputFormatters: InputRules.password,
                maxLength: 128,
                enabled: !_busy,
                obscureText: !_showPassword,
                enableSuggestions: false,
                autocorrect: false,
                autofillHints: const [AutofillHints.password],
                onChanged: (_) {
                  if (_passwordError != null) {
                    setState(() => _passwordError = null);
                  }
                },
                decoration: InputDecoration(
                  labelText: 'Contraseña',
                  suffixIcon: IconButton(
                    tooltip: _showPassword
                        ? 'Ocultar contraseña'
                        : 'Mostrar contraseña',
                    onPressed: _busy
                        ? null
                        : () => setState(() => _showPassword = !_showPassword),
                    icon: Icon(
                      _showPassword
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                    ),
                  ),
                  errorText: _passwordError,
                  helperText: _creating
                      ? 'Al menos 12 caracteres con mayúscula, minúscula, número y símbolo.'
                      : null,
                  helperMaxLines: 6,
                  errorMaxLines: 3,
                ),
              ),
              const SizedBox(height: 24),
              if (_notice != null)
                Semantics(liveRegion: true, child: Text(_notice!)),
              if (_error != null)
                Semantics(
                  liveRegion: true,
                  child: Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              FilledButton(
                onPressed: _canSubmit ? _submit : null,
                child: Text(
                  _busy
                      ? 'Procesando…'
                      : _creating
                      ? 'Crear cuenta'
                      : 'Iniciar sesión',
                ),
              ),
              if (widget.register != null)
                TextButton(
                  onPressed: _busy
                      ? null
                      : () => setState(() {
                          _creating = !_creating;
                          _showPassword = false;
                          _error = null;
                          _notice = null;
                          _emailError = null;
                          _passwordError = null;
                        }),
                  child: Text(
                    _creating ? 'Ya tengo una cuenta' : 'Crear cuenta',
                  ),
                ),
              if (const bool.fromEnvironment('dart.vm.product') == false) ...[
                const SizedBox(height: 8),
                TextButton.icon(
                  key: const ValueKey('quick-test-login'),
                  icon: const Icon(Icons.bolt, size: 16),
                  onPressed: _busy
                      ? null
                      : () {
                          _email.text = 'cliente.uta@test.ec';
                          _password.text = 'Calzado2026!uta';
                          _submit();
                        },
                  label: const Text('Acceso rápido (cliente.uta@test.ec)'),
                ),
              ],
            ],
          ),
        ),
      ),
    ),
  );
}
