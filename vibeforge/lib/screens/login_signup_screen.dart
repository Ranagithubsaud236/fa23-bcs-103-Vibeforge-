// lib/screens/login_signup_screen.dart
import 'dart:ui'; // For BackdropFilter

import 'package:flutter/material.dart';

// Import your custom FirebaseService and Validators
import '../firebase_service.dart';
import '../validators.dart';
// Import your screens
import 'home_screen.dart';
import 'signup_screen.dart';

// --- Reusable Widgets (Restored to VibeForge UI) ---

Widget _buildTextField({
  required String hint,
  required IconData icon,
  bool obscureText = false,
  TextEditingController? controller,
  String? errorText, // Added for error display
  ValueChanged<String>? onChanged, // Added for live validation
  VoidCallback? toggleObscureText, // For password visibility toggle
  bool isPassword = false, // Flag to indicate if it's a password field
}) {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      TextField(
        controller: controller,
        obscureText: obscureText,
        style: const TextStyle(color: Colors.white),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: TextStyle(color: Colors.white.withOpacity(0.7)),
          prefixIcon: Icon(icon, color: Colors.white70),
          suffixIcon: isPassword && toggleObscureText != null
              ? IconButton(
                  icon: Icon(
                    obscureText ? Icons.visibility_off : Icons.visibility,
                    color: Colors.white70,
                  ),
                  onPressed: toggleObscureText,
                )
              : null,
          filled: true,
          fillColor: Colors.white.withOpacity(0.1),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: Colors.white.withOpacity(0.2)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Colors.white, width: 1.5),
          ),
        ),
        onChanged: onChanged, // Pass onChanged to TextField
      ),
      if (errorText != null)
        Padding(
          padding: const EdgeInsets.only(left: 12.0, top: 4.0),
          child: Text(
            errorText,
            style: const TextStyle(color: Colors.red, fontSize: 12),
          ),
        ),
    ],
  );
}

Widget _buildDivider() {
  return Row(
    children: [
      Expanded(child: Divider(color: Colors.white.withOpacity(0.3))),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16.0),
        child: Text(
          'Or continue with',
          style: TextStyle(color: Colors.white.withOpacity(0.8)),
        ),
      ),
      Expanded(child: Divider(color: Colors.white.withOpacity(0.3))),
    ],
  );
}

Widget _buildSocialButton({
  required String iconPath,
  required VoidCallback?
      onPressed, // Made nullable to accept `null` when disabled
}) {
  return GestureDetector(
    onTap: onPressed, // Pass the nullable onPressed directly
    child: Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.1),
        borderRadius: BorderRadius.circular(30), // Made circular
        border: Border.all(color: Colors.white.withOpacity(0.2)),
      ),
      child: Image.asset(iconPath,
          height: 30,
          width: 30,
          errorBuilder: (context, error, stackTrace) =>
              const Icon(Icons.error, color: Colors.white)),
    ),
  );
}

// Replaced with Snackbar style for consistency and non-blocking UX
void _showSnackBar(BuildContext context, String message,
    {Color color = Colors.red}) {
  if (!context.mounted) return; // Ensure context is still valid
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(message, style: const TextStyle(color: Colors.white)),
      backgroundColor: color,
      duration: const Duration(seconds: 3),
    ),
  );
}

// --- End Reusable Widgets ---

class LoginSignupScreen extends StatefulWidget {
  const LoginSignupScreen({super.key});

  @override
  State<LoginSignupScreen> createState() => _LoginSignupScreenState();
}

class _LoginSignupScreenState extends State<LoginSignupScreen> {
  bool _obscurePassword = true;
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  bool _isLoading = false;

  String? _emailError;
  String? _passwordError;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  // Navigation function that explicitly pushes Home and removes all previous routes
  void _navigateToHomeAndClearStack() {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (context) => const HomeScreen()),
      (Route<dynamic> route) => false, // Remove all routes below
    );
  }

  void _navigateToSignup(BuildContext context) {
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) =>
            const SignupScreen(),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          const begin = Offset(1.0, 0.0); // Start from right
          const end = Offset.zero;
          const curve = Curves.easeOutCubic; // Smooth entry curve
          var tween =
              Tween(begin: begin, end: end).chain(CurveTween(curve: curve));
          return SlideTransition(
            position: animation.drive(tween),
            child: FadeTransition(
              // Add fade for stunning effect
              opacity: CurvedAnimation(
                parent: animation,
                curve: Curves.easeInCubic, // Fade in
              ),
              child: child,
            ),
          );
        },
      ),
    );
  }

  // Firebase Email/Password Login
  Future<void> _loginWithEmailPassword() async {
    if (!mounted) return; // Ensure widget is still mounted

    setState(() {
      _emailError = null;
      _passwordError = null;
      _isLoading = true; // Set loading to true immediately
    });

    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();

    _emailError = Validators.validateEmail(email);
    _passwordError = Validators.validatePassword(password);

    if (_emailError != null || _passwordError != null) {
      setState(() => _isLoading = false); // Reset loading on validation failure
      _showSnackBar(context, 'Please correct the input errors.',
          color: Colors.orange);
      return; // Exit function
    }

    try {
      final user = await FirebaseService.loginWithEmail(email, password);

      if (!mounted) return; // Check mounted again after async call

      if (user != null && !user.emailVerified) {
        await FirebaseService.sendEmailVerification();
        if (!mounted) return;
        _showSnackBar(context,
            'Please verify your email. A new verification link has been sent.',
            color: Colors.orange);
        // Do not navigate to home if email is not verified
        return;
      }

      // If login is successful and email is verified, navigate to home screen
      _navigateToHomeAndClearStack();
    } on Exception catch (e) {
      // Catch Exception to use friendly messages from FirebaseService
      if (!mounted) return; // Ensure widget is still mounted
      _showSnackBar(
          context, e.toString()); // Display the friendly error message
      // Explicitly set isLoading to false here for immediate feedback on error.
      setState(() {
        _isLoading = false;
      });
    } finally {
      // This block ensures _isLoading is always set to false when the async operation finishes,
      // regardless of whether it succeeded or failed. This is crucial for UI responsiveness.
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  // Google Sign-in
  Future<void> _signInWithGoogle() async {
    if (!mounted) return;

    setState(() => _isLoading = true);
    try {
      final user = await FirebaseService.signInWithGoogle();
      if (!mounted) return;
      if (user != null) {
        _navigateToHomeAndClearStack(); // Navigate to home if Google sign-in is successful
      }
    } on Exception catch (e) {
      if (!mounted) return;
      _showSnackBar(context, e.toString());
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _resetPassword() async {
    if (!mounted) return;
    final email = _emailController.text.trim();

    final emailValidationError = Validators.validateEmail(email);
    if (emailValidationError != null) {
      setState(() {
        _emailError = emailValidationError;
      });
      _showSnackBar(context, emailValidationError, color: Colors.orange);
      return;
    }

    try {
      await FirebaseService.sendPasswordResetEmail(email);
      if (!mounted) return;
      _showSnackBar(context, 'Password reset email sent to $email',
          color: Colors.green);
    } on Exception catch (e) {
      if (!mounted) return;
      _showSnackBar(context, e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          // Background Image with Blur (Restored to VibeForge UI)
          Container(
            decoration: const BoxDecoration(
              image: DecorationImage(
                image: AssetImage(
                    'assets/still-life-wireless-cyberpunk-headphones.jpg'),
                fit: BoxFit.cover,
              ),
            ),
          ),
          // Frosted Glass Effect (Restored to VibeForge UI)
          BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
            child: Container(
              color: Colors.black.withOpacity(0.4),
            ),
          ),
          // Content
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // App Logo (Restored to VibeForge UI)
                    Image.asset(
                      'assets/logo.png',
                      height: 80,
                      width: 80,
                      errorBuilder: (context, error, stackTrace) => const Icon(
                          Icons.music_note,
                          size: 80,
                          color: Colors.white), // Fallback
                    ),
                    const SizedBox(height: 16),
                    // App Name (Restored to VibeForge UI)
                    const Text(
                      'VibeForge',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 42,
                        fontWeight: FontWeight.bold,
                        fontFamily: 'Poppins', // Use a custom font
                      ),
                    ),
                    const SizedBox(height: 8),
                    // Slogan (Restored to VibeForge UI)
                    Text(
                      'Craft Your Sound',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.8),
                        fontSize: 18,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                    const SizedBox(height: 48),
                    // Email Field
                    _buildTextField(
                      hint: 'Email Address',
                      icon: Icons.email_outlined,
                      controller: _emailController,
                      errorText: _emailError,
                      onChanged: (value) {
                        setState(() {
                          _emailError = Validators.validateEmail(value);
                        });
                      },
                    ),
                    const SizedBox(height: 16),
                    // Password Field
                    _buildTextField(
                      hint: 'Password',
                      icon: Icons.lock_outline,
                      obscureText: _obscurePassword,
                      controller: _passwordController,
                      errorText: _passwordError,
                      onChanged: (value) {
                        setState(() {
                          _passwordError = Validators.validatePassword(value);
                        });
                      },
                      isPassword: true,
                      toggleObscureText: () {
                        setState(() {
                          _obscurePassword = !_obscurePassword;
                        });
                      },
                    ),
                    const SizedBox(height: 12),
                    // Forgot Password
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: _isLoading
                            ? null
                            : () => _resetPassword(), // Use `() =>` for async
                        child: const Text(
                          'Forgot Password?',
                          style: TextStyle(
                            color: Colors.deepPurpleAccent,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    // Login Button
                    _buildLoginButton(context),
                    const SizedBox(height: 16),
                    // "Or continue with" text
                    _buildDivider(),
                    const SizedBox(height: 16),
                    // Social Logins
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _buildSocialButton(
                            iconPath: 'assets/google.png',
                            onPressed: _isLoading
                                ? null
                                : () =>
                                    _signInWithGoogle()), // Use `() =>` for async
                      ],
                    ),
                    const SizedBox(height: 32),
                    // Signup Text
                    _buildSignupText(context),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoginButton(BuildContext context) {
    return ElevatedButton(
      onPressed: _isLoading
          ? null
          : () => _loginWithEmailPassword(), // Use `() =>` for async
      style: ElevatedButton.styleFrom(
        padding: const EdgeInsets.symmetric(vertical: 16),
        backgroundColor: Colors.deepPurpleAccent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        elevation: 8,
        shadowColor: Colors.deepPurpleAccent.withOpacity(0.5),
      ),
      child: _isLoading
          ? const CircularProgressIndicator(color: Colors.white)
          : const Text(
              'LOGIN',
              style: TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
    );
  }

  Widget _buildSignupText(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          "Don't have an account? ",
          style: TextStyle(color: Colors.white.withOpacity(0.8)),
        ),
        GestureDetector(
          onTap: () {
            _navigateToSignup(context);
          },
          child: const Text(
            'Sign Up',
            style: TextStyle(
              color: Colors.deepPurpleAccent,
              fontWeight: FontWeight.bold,
              decoration: TextDecoration.underline,
            ),
          ),
        ),
      ],
    );
  }
}
