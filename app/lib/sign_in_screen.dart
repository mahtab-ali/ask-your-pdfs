import 'package:flutter/material.dart';
import 'package:nestcore_flutter/nestcore_flutter.dart';

import 'main.dart';

/// One screen, two stages: email, then the code from the email.
/// New users: signUpWithEmail → verifySignUp. Returning users: signInWithEmail → verifySignIn.
class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final _email = TextEditingController();
  final _code = TextEditingController();
  bool _newUser = false;
  bool _codeSent = false;
  bool _busy = false;
  String? _error;

  Future<void> _sendCode() async {
    final email = _email.text.trim();
    if (email.isEmpty) return;
    await _run(() async {
      if (_newUser) {
        await nestcore.auth.signUpWithEmail(email);
      } else {
        await nestcore.auth.signInWithEmail(email);
      }
      setState(() => _codeSent = true);
    });
  }

  Future<void> _verify() async {
    final email = _email.text.trim();
    final code = _code.text.trim();
    await _run(() async {
      if (_newUser) {
        await nestcore.auth.verifySignUp(email: email, otp: code);
      } else {
        await nestcore.auth.verifySignIn(email: email, otp: code);
      }
      // The SDK stores the session; the app's auth gate switches screens.
    });
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } on NestCoreException catch (e) {
      debugPrint('auth error: ${e.statusCode ?? ''} ${e.code ?? ''} ${e.message}');
      setState(() => _error = '${e.code ?? 'Error'}: ${e.message}');
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Ask Your PDFs')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Text(_codeSent ? 'Enter the code we emailed you' : 'Sign in with your email',
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 16),
          if (!_codeSent) ...[
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('Sign in')),
                ButtonSegment(value: true, label: Text('Create account')),
              ],
              selected: {_newUser},
              onSelectionChanged: (s) => setState(() => _newUser = s.first),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              decoration: const InputDecoration(labelText: 'Email', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 16),
            FilledButton(onPressed: _busy ? null : _sendCode, child: const Text('Send code')),
          ] else ...[
            Text(_email.text.trim()),
            const SizedBox(height: 12),
            TextField(
              controller: _code,
              keyboardType: TextInputType.number,
              maxLength: 6,
              decoration: const InputDecoration(labelText: 'Code', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 8),
            FilledButton(onPressed: _busy ? null : _verify, child: const Text('Verify')),
            TextButton(
              onPressed: _busy ? null : () => setState(() => _codeSent = false),
              child: const Text('Use a different email'),
            ),
          ],
          if (_busy) const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator())),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ),
        ],
      ),
    );
  }
}
