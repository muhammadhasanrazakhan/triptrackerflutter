import 'package:flutter/material.dart';
import 'src/screens/splash_screen.dart';
import 'src/screens/trip_list_screen.dart';
import 'src/screens/trip_detail_screen.dart';
import 'src/screens/tracking_screen.dart';
import 'package:background_locator_2/background_locator.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await BackgroundLocator.initialize();
  runApp(const TripTrackerApp());
}

class TripTrackerApp extends StatelessWidget {
  const TripTrackerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Trip Tracker',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: Colors.grey[100],

        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.indigo, // your main theme color
          primary: const Color.fromARGB(255, 69, 80, 167), // 🌌 darker indigo shade
        ),

        appBarTheme: const AppBarTheme(
          backgroundColor: Color.fromARGB(255, 65, 83, 214), // slightly darker Indigo
          foregroundColor: Colors.white,
          elevation: 3,
          centerTitle: true,
          titleTextStyle: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.5,
            color: Colors.white,
          ),
          iconTheme: IconThemeData(color: Colors.white),
        ),

      ),
      initialRoute: '/splash',
      routes: {
        '/splash': (context) => const SplashScreen(),
        '/trips': (context) => const TripListScreen(),
        '/tripDetail': (context) => const TripDetailScreen(),
        '/tracking': (context) => const TrackingScreen(),
      },
    );
  }
}