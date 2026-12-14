import 'package:flutter/material.dart';
import 'package:nestcore_flutter/nestcore_flutter.dart';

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
      home: const HomeScreen(),
    );
  }
}

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Ask Your PDFs')),
      body: const Center(child: Text('Your PDFs will show up here.')),
    );
  }
}
