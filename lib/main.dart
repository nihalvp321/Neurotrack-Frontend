import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

import 'screens/splash_screen.dart';
import 'theme/app_colors.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await dotenv.load(fileName: ".env");
  runApp(const NeurotrackApp());
}

class NeurotrackApp extends StatelessWidget {
  const NeurotrackApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Neurotrack',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.deepViolet,
          primary: AppColors.deepViolet,
          secondary: AppColors.vibrantPink,
        ),
        useMaterial3: true,
        scaffoldBackgroundColor: AppColors.pureWhite,
        textTheme: GoogleFonts.poppinsTextTheme(
          Theme.of(context).textTheme.copyWith(
            displayLarge: const TextStyle(fontSize: 28),
            displayMedium: const TextStyle(fontSize: 24),
            displaySmall: const TextStyle(fontSize: 20),
            headlineMedium: const TextStyle(fontSize: 18),
            titleLarge: const TextStyle(fontSize: 16),
            bodyLarge: const TextStyle(fontSize: 14),
            bodyMedium: const TextStyle(fontSize: 13),
            bodySmall: const TextStyle(fontSize: 11),
          ),
        ),
      ),
      home: const SplashScreen(),
    );
  }
}
