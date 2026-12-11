import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'data/api_service.dart';
import 'screens/welcome_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final api = ApiService();
  await api.loadSettings();
  runApp(MyAiAssistantApp(api: api));
}

class MyAiAssistantApp extends StatelessWidget {
  final ApiService api;
  const MyAiAssistantApp({super.key, required this.api});

  @override
  Widget build(BuildContext context) {
    // ApiService доступен всем экранам через RepositoryProvider.
    return RepositoryProvider<ApiService>.value(
      value: api,
      child: MaterialApp(
        title: 'Мой AI-помощник',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true),
        darkTheme: ThemeData(
          colorSchemeSeed: Colors.indigo,
          brightness: Brightness.dark,
          useMaterial3: true,
        ),
        home: const WelcomeScreen(),
      ),
    );
  }
}
