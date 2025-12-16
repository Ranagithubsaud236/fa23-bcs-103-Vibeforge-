import 'package:flutter/material.dart';

// Import the new FirebaseService
import 'firebase_service.dart';
// Import your screens
import 'screens/home_screen.dart';
import 'screens/login_signup_screen.dart'; // Your login screen
import 'screens/signup_screen.dart'; // Your signup screen
import 'screens/splash_screen.dart';

void main() async {
  WidgetsFlutterBinding
      .ensureInitialized(); // Ensure Flutter bindings are initialized
  await FirebaseService.initialize(); // Initialize Firebase using your service
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'VibeForge',
      theme: ThemeData(
        primarySwatch:
            Colors.deepPurple, // Using a color closer to your app's theme
        visualDensity: VisualDensity.adaptivePlatformDensity,
        fontFamily:
            'Inter', // Ensure 'Inter' font is available or remove/replace
      ),
      debugShowCheckedModeBanner: false,
      initialRoute: '/',
      routes: {
        '/': (context) => const SplashScreen(),
        '/login': (context) =>
            const LoginSignupScreen(), // Your primary login screen
        '/signup': (context) => const SignupScreen(), // Your signup screen
        '/home': (context) =>
            const HomeScreen(), // Your authenticated home screen
      },
    );
  }
}
