import 'package:flutter/material.dart';
import 'package:animate_gradient/animate_gradient.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../core/app_spacing.dart';
import '../../view_models/login_view_model.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Login(),
    );
  }
}

class Login extends StatefulWidget {
  const Login({super.key});

  @override
  State<Login> createState() => _LoginState();
}

class _LoginState extends State<Login> {
  final _formKey = GlobalKey();


  @override
  Widget build(BuildContext context) {

    final colorScheme = Theme.of(context).colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;

    final primaryColors = isDark
        ? [
      colorScheme.onPrimaryFixed,
      colorScheme.primaryContainer,
      colorScheme.surfaceContainerLowest,
      colorScheme.surfaceContainerHigh,
      ] : [
      colorScheme.primary,
      colorScheme.tertiary,
      colorScheme.secondary,
      colorScheme.onPrimaryFixedVariant,
      ];

    final secondaryColors = isDark
        ? [
      colorScheme.surface,
      colorScheme.secondaryContainer,
      colorScheme.surfaceContainerLowest,
      colorScheme.surfaceContainerHighest,
      ] : [
      colorScheme.surfaceContainerLowest,
      colorScheme.primaryContainer,
      colorScheme.secondaryContainer,
      colorScheme.primary,
      ];

    return AnimateGradient(
      primaryBeginGeometry: const AlignmentDirectional(0, 1),
      primaryEndGeometry: const AlignmentDirectional(0, 2),
      secondaryBeginGeometry: const AlignmentDirectional(2, 0),
      secondaryEndGeometry: const AlignmentDirectional(0, -0.8),
      primaryColors: primaryColors,
      secondaryColors: secondaryColors,
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          const double wideLayoutBreakpoint = 600.0;
          bool useWideLayout = constraints.maxWidth > wideLayoutBreakpoint;

          return useWideLayout
              ? _buildWideLayout(constraints,isDark)
              : _buildNarrowLayout(constraints, isDark);
        },
      ),
    );
  }

  /// The form card is slightly see-through so the animated gradient shows.
  Color _cardColor() {
    final colors = Theme.of(context).colorScheme;
    final surface = colors.brightness == Brightness.dark
        ? colors.surfaceContainerLow
        : colors.surfaceContainerLowest;
    return surface.withValues(alpha: 0.9);
  }

  // A wide layout, typically for tablets or landscape mode.
  Widget _buildWideLayout(BoxConstraints constraints, bool isDark) {
    return SizedBox.expand(
      child: Padding(
          padding: EdgeInsets.all(context.space.xxl),
          child: SingleChildScrollView(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                Image.asset("assets/images/logo.gif"),
                Expanded(
                  child: Card(
                    elevation: 6,
                    color: _cardColor(),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: LoginForm(key: _formKey),
                  ),
                )
              ],
                    ),
          ),
      ),
    );
  }
  // A narrow layout, typically for phones in portrait mode.
  Widget _buildNarrowLayout(BoxConstraints constraints, bool isDark) {
    return Center(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(context.space.xl),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Image.asset("assets/images/logo.gif", height: 160),
              SizedBox(height: context.space.xl),
              Card(
                elevation: 6,
                color: _cardColor(),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
                child: LoginForm(key: _formKey),
              ),
            ],
          ),
        ),
    );
  }
}

class LoginForm extends StatefulWidget {
  const LoginForm({super.key, this.auth});

  /// Signs the player in. It can be replaced in tests.
  final FirebaseAuth? auth;

  @override
  State<LoginForm> createState() => _LoginFormState();
}

class _LoginFormState extends State<LoginForm> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  late final _model = LoginViewModel(auth: widget.auth);
  bool _obscure = true;

  void _clearFeedback(String _) => _model.clearFeedback();

  /// Switches the form, keeping the email but clearing the passwords.
  void _showMode(AuthMode mode) {
    final email = _email.text;
    _formKey.currentState?.reset();
    _email.text = email;
    _password.clear();
    _confirm.clear();
    FocusScope.of(context).unfocus();
    setState(() => _obscure = true);
    _model.showMode(mode);
  }

  Future<void> _submit() async {
    if (_model.loading || !_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    // After a reset link is sent the view-model goes back to the sign-in
    // form. The form is not reset here: that would hide the confirmation.
    await _model.submit(email: _email.text, password: _password.text);
  }

  Future<void> _continueAsGuest() {
    FocusScope.of(context).unfocus();
    return _model.continueAsGuest();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;

    final inputFillColor = isDark
        ? colorScheme.surfaceContainerHighest.withValues(alpha: 0.6)
        : colorScheme.surface.withValues(alpha: 0.9);

    final inputTextStyle = theme.textTheme.bodyLarge?.copyWith(
      color: colorScheme.onSurface,
    );

    final inputDecorationTheme = InputDecoration(
      filled: true,
      fillColor: inputFillColor,
      labelStyle: theme.textTheme.bodyLarge?.copyWith(
        color: colorScheme.onSurfaceVariant,
      ),
      hintStyle: theme.textTheme.bodyLarge?.copyWith(
        color: colorScheme.onSurfaceVariant.withValues(alpha: 0.7),
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: colorScheme.outline.withValues(alpha: 0.5)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: colorScheme.outline.withValues(alpha: 0.5)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: colorScheme.primary, width: 2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: colorScheme.error),
      ),
    );

    return ListenableBuilder(
      listenable: _model,
      builder: (context, _) => Padding(
      padding: EdgeInsets.all(context.space.xl),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: context.space.lg,
          children: [
            Text(
              _model.title,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            TextFormField(
              controller: _email,
              readOnly: _model.loading,
              onChanged: _clearFeedback,
              keyboardType: TextInputType.emailAddress,
              textInputAction: _model.mode == AuthMode.resetPassword
                  ? TextInputAction.done
                  : TextInputAction.next,
              onFieldSubmitted: _model.mode == AuthMode.resetPassword
                  ? (_) => _submit()
                  : null,
              style: inputTextStyle,
              validator: validateEmail,
              decoration: inputDecorationTheme.copyWith(
                labelText: 'Email',
                prefixIcon: Icon(
                  Icons.email_outlined,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            if (_model.mode != AuthMode.resetPassword)
              TextFormField(
                controller: _password,
                readOnly: _model.loading,
                onChanged: _clearFeedback,
                textInputAction: _model.mode == AuthMode.register
                    ? TextInputAction.next
                    : TextInputAction.done,
                onFieldSubmitted: _model.mode == AuthMode.signIn
                    ? (_) => _submit()
                    : null,
                obscureText: _obscure,
                style: inputTextStyle,
                validator: _model.validatePassword,
                decoration: inputDecorationTheme.copyWith(
                  labelText: 'Password',
                  prefixIcon: Icon(
                    Icons.lock_outline,
                    color: colorScheme.onSurfaceVariant,
                  ),
                  suffixIcon: IconButton(
                    tooltip: _obscure ? 'Show password' : 'Hide password',
                    icon: Icon(_obscure ? Icons.visibility : Icons.visibility_off),
                    onPressed: () => setState(() => _obscure = !_obscure),
                  ),
                ),
              ),
            if (_model.mode == AuthMode.register)
              TextFormField(
                controller: _confirm,
                readOnly: _model.loading,
                onChanged: _clearFeedback,
                onFieldSubmitted: (_) => _submit(),
                obscureText: _obscure,
                style: inputTextStyle,
                validator: (value) => value == _password.text
                    ? null
                    : 'Passwords do not match',
                decoration: inputDecorationTheme.copyWith(
                  labelText: 'Confirm password',
                ),
              ),
            if (_model.resetRequested)
              Semantics(
                liveRegion: true,
                child: const Text(
                  'If an account uses this email, a reset link is on its way.',
                ),
              ),
            if (_model.error case final String message)
              Semantics(
                liveRegion: true,
                child: Text(
                  message,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colorScheme.error,
                  ),
                ),
              ),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton(
                onPressed: _model.loading ? null : _submit,
                child: _model.loading
                    ? const SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(_model.buttonLabel),
              ),
            ),
            if (_model.mode == AuthMode.signIn) ...[
              Wrap(
                alignment: WrapAlignment.center,
                children: [
                  TextButton(
                    onPressed: _model.loading
                        ? null
                        : () => _showMode(AuthMode.register),
                    child: const Text('Create account'),
                  ),
                  TextButton(
                    onPressed: _model.loading
                        ? null
                        : () => _showMode(AuthMode.resetPassword),
                    child: const Text('Forgot password?'),
                  ),
                ],
              ),
              OutlinedButton(
                onPressed: _model.loading ? null : _continueAsGuest,
                child: const Text('Continue as guest'),
              ),
            ] else
              TextButton(
                onPressed: _model.loading ? null : () => _showMode(AuthMode.signIn),
                child: const Text('Back to sign in'),
              ),
          ],
        ),
      ),
      ),
    );
  }

  @override
  void dispose() {
    _model.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }
}

String? validateEmail(String? v) {
  if (v == null || v.trim().isEmpty) {
    return 'Email is required';
  }
  final ok = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
      .hasMatch(v.trim());
  return ok ? null : 'Enter a valid email';
}
