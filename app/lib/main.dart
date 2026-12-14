import 'package:flutter/material.dart';
import 'package:nestcore_flutter/nestcore_flutter.dart';

import 'library_screen.dart';
import 'sign_in_screen.dart';

late final NestCoreClient nestcore;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await EnvConfig.initialize();
  nestcore = NestCoreClient.create();
  runApp(const AskYourPdfsApp());
}

class AskYourPdfsApp extends StatelessWidget {
  const AskYourPdfsApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Ask Your PDFs',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: const Color(0xFF3B5BDB),
        useMaterial3: true,
      ),
      home: const AuthGate(),
    );
  }
}

/// Waits for the stored session, then shows the library or the sign-in screen.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: nestcore.auth,
      builder: (context, _) {
        if (nestcore.auth.state is AuthInitialState) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        return nestcore.auth.isAuthenticated ? const LibraryScreen() : const SignInScreen();
      },
    );
  }
}
