// lib/screens/signup_screen.dart
import 'dart:ui'; // For BackdropFilter

import 'package:flutter/material.dart';
import 'package:page_transition/page_transition.dart'; // For page transitions

// Import your custom FirebaseService and Validators
import '../firebase_service.dart';
import '../validators.dart';
import 'home_screen.dart'; // Your home screen for Google Sign-in redirect
// Import your screens
import 'login_signup_screen.dart'; // Your login screen

// --- Reusable Widgets (from login_signup_screen.dart, copied for self-containment and VibeForge UI) ---
Widget _buildTextField({
  required String hint,
  required IconData icon,
  bool obscureText = false,
  TextEditingController? controller,
  String? errorText,
  ValueChanged<String>? onChanged,
  VoidCallback? toggleObscureText,
  bool isPassword = false,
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
        onChanged: onChanged,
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

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});

  @override
  State<SignupScreen> createState() => _SignupPageState();
}

class _SignupPageState extends State<SignupScreen> {
  bool _obscurePassword = true;
  final TextEditingController _usernameController =
      TextEditingController(); // NEW: Username controller
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmPasswordController =
      TextEditingController();
  bool _isLoading = false;

  String? _usernameError; // NEW: Username error state
  String? _emailError;
  String? _passwordError;

  @override
  void dispose() {
    // This dispose method should be unique
    _usernameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  // Navigation function that explicitly pushes Home and removes all previous routes
  void _navigateToHomeAndClearStack() {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (context) => const HomeScreen()),
      (Route<dynamic> route) => false, // Remove all routes below
    );
  }

  void _navigateToLogin(BuildContext context) {
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) =>
            const LoginSignupScreen(),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          const begin = Offset(-1.0, 0.0); // Start from left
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

  // Firebase Email/Password Signup
  Future<void> _signUp() async {
    // IMPORTANT: Check mounted at the very beginning for async operations
    if (!mounted) return;

    setState(() {
      _usernameError = null; // Reset username error
      _emailError = null;
      _passwordError = null;
      _isLoading = true; // Set loading to true immediately
    });

    final username = _usernameController.text.trim();
    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();
    final confirmPassword = _confirmPasswordController.text.trim();

    // Perform client-side validation
    _usernameError = Validators.validateUsername(username);
    _emailError = Validators.validateEmail(email);
    _passwordError = Validators.validatePassword(password);

    // If any validation errors, show snackbar and reset loading state
    if (_usernameError != null ||
        _emailError != null ||
        _passwordError != null) {
      setState(() => _isLoading = false); // Reset loading on validation failure
      _showSnackBar(context, 'Please correct the input errors.',
          color: Colors.orange);
      return; // Exit function
    }
    if (password != confirmPassword) {
      setState(() => _isLoading = false); // Reset loading on password mismatch
      _showSnackBar(context, 'Passwords do not match.', color: Colors.orange);
      return; // Exit function
    }

    try {
      // Attempt to sign up with Firebase
      final user =
          await FirebaseService.signUpWithEmail(email, password, username);

      // Check mounted again after the async Firebase call
      if (!mounted) return;

      if (user != null) {
        // Send email verification
        await FirebaseService.sendEmailVerification();
        if (!mounted) return;

        _showSnackBar(context,
            'Verification email sent to $email. Please verify your email.',
            color: Colors.green);

        // Add a small delay for the user to read the message
        await Future.delayed(const Duration(milliseconds: 500));
        if (!mounted) return;

        // Navigate to login page upon successful signup and email verification sent
        // Using pushReplacement ensures the back stack is managed correctly.
        Navigator.pushReplacement(
          context,
          PageTransition(
            type: PageTransitionType.bottomToTop,
            duration: const Duration(milliseconds: 350),
            child:
                const LoginSignupScreen(), // Navigate back to LoginSignupScreen
          ),
        );
      }
    } on Exception catch (e) {
      // Catch any exception thrown by FirebaseService
      if (!mounted) return; // Ensure widget is still mounted
      _showSnackBar(
          context, e.toString()); // Display the friendly error message
      // Explicitly set isLoading to false here for immediate feedback on error.
      // This is redundant with finally, but adds robustness in edge cases.
      setState(() {
        _isLoading = false;
      });
    } finally {
      // This block ensures _isLoading is always set to false when the async operation finishes,
      // regardless of whether it succeeded or failed. This is crucial for UI responsiveness.
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _googleSignIn() async {
    if (!mounted) return;

    setState(() => _isLoading = true);

    try {
      final user = await FirebaseService.signInWithGoogle();

      if (!mounted) return;

      if (user != null) {
        // Wait for Firebase state to settle
        await Future.delayed(const Duration(milliseconds: 300));

        if (!mounted) return;

        // Navigate to home page after successful Google sign-in
        _navigateToHomeAndClearStack();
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
                      'assets/logo.png', // Replaced Icon with Image.asset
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
                    // Username Field (NEW, VibeForge style)
                    _buildTextField(
                      hint: 'Username',
                      icon: Icons.person_outline,
                      controller: _usernameController,
                      errorText: _usernameError,
                      onChanged: (value) {
                        setState(() {
                          _usernameError = Validators.validateUsername(value);
                        });
                      },
                    ),
                    const SizedBox(height: 16),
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
                    const SizedBox(height: 16),
                    // Confirm Password Field
                    _buildTextField(
                      hint: 'Confirm Password',
                      icon: Icons.lock_reset_outlined,
                      obscureText: true,
                      controller: _confirmPasswordController,
                      errorText:
                          _passwordError, // Re-use password error for consistency
                      onChanged: (value) {
                        // Validate password again for confirmation, or add separate confirmPassword validation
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
                    const SizedBox(height: 24),
                    // Sign Up Button
                    _buildSignupButton(context),
                    const SizedBox(height: 16),
                    // "Or continue with" text
                    _buildDivider(),
                    const SizedBox(height: 16),
                    // Social Logins (Same as Login Screen)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _buildSocialButton(
                            iconPath: 'assets/google.png',
                            onPressed: _isLoading
                                ? null
                                : () =>
                                    _googleSignIn()), // Use `() =>` for async
                      ],
                    ),
                    const SizedBox(height: 32),
                    // Login Text
                    _buildLoginText(context),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSignupButton(BuildContext context) {
    return ElevatedButton(
      onPressed: _isLoading ? null : () => _signUp(), // Use `() =>` for async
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
              'SIGN UP',
              style: TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
    );
  }

  Widget _buildLoginText(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          "Already have an account? ",
          style: TextStyle(color: Colors.white.withOpacity(0.8)),
        ),
        GestureDetector(
          onTap: () {
            _navigateToLogin(context);
          },
          child: const Text(
            'Login',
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
