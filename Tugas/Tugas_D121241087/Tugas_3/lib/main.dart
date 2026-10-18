import 'package:flutter/material.dart';

import 'ui/screens/home_screen.dart';

void main() {
  runApp(const WorldExplorerApp());
}

class WorldExplorerApp extends StatelessWidget {
  const WorldExplorerApp({super.key});

  @override
  Widget build(BuildContext context) {
    const seedColor = Color(0xFF53D7C2);

    return MaterialApp(
      title: 'World Explorer',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: seedColor,
          brightness: Brightness.dark,
          surface: const Color(0xFF101A2B),
        ),
        scaffoldBackgroundColor: const Color(0xFF0A1220),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.transparent,
          foregroundColor: Colors.white,
          elevation: 0,
          centerTitle: false,
        ),
        textTheme: ThemeData.dark().textTheme.apply(
              bodyColor: const Color(0xFFF2F6FC),
              displayColor: const Color(0xFFF2F6FC),
            ),
      ),
      home: const HomeScreen(),
    );
  }
}
