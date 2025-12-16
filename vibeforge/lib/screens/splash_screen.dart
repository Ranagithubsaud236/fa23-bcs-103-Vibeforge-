import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  late VideoPlayerController _controller;
  // Define a minimum duration for the splash screen, in case the video is too short
  final int _minimumSplashDurationSeconds = 8; // 3 seconds

  @override
  void initState() {
    super.initState();
    // Initialize the video controller with your video asset
    _controller = VideoPlayerController.asset('assets/splash.mp4')
      ..initialize().then((_) {
        // Ensure the first frame is shown and then play the video.
        setState(() {}); // Rebuild to show the first frame of the video
        _controller.play();
      });

    // Listen for video playback completion
    _controller.addListener(() {
      if (_controller.value.position == _controller.value.duration) {
        // Video has finished playing, navigate to login screen
        _navigateToLogin();
      }
    });

    // Also set a timer for a minimum splash screen duration
    // This handles cases where the video might be very short or load quickly.
    Future.delayed(Duration(seconds: _minimumSplashDurationSeconds), () {
      if (mounted) {
        // Check if the widget is still in the tree before navigating
        _navigateToLogin();
      }
    });
  }

  // Helper method to navigate to the login screen
  void _navigateToLogin() {
    // Check if navigation has already occurred or if the widget is still mounted
    // This prevents multiple navigations if both the video ends and the timer finishes
    if (ModalRoute.of(context)?.isCurrent ?? false) {
      Navigator.of(context).pushReplacementNamed('/login');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black, // Full black background
      body: Center(
        child: _controller.value.isInitialized
            ? Container(
                color: Colors.black, // Ensure area around video is black
                child: AspectRatio(
                  aspectRatio: _controller.value.aspectRatio,
                  child: VideoPlayer(_controller),
                ),
              )
            : Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Placeholder for your logo if video isn't loaded yet
                  const Icon(
                    Icons.music_note, // Placeholder icon
                    size: 100,
                    color: Colors.purpleAccent,
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'VibeForge',
                    style: TextStyle(
                      fontSize: 48,
                      fontWeight: FontWeight.bold,
                      color: Colors.white.withOpacity(0.9),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Forge Your Mood Into Music',
                    style: TextStyle(
                      fontSize: 20,
                      color: Colors.white.withOpacity(0.7),
                    ),
                  ),
                  const SizedBox(height: 20),
                  const CircularProgressIndicator(
                    valueColor: AlwaysStoppedAnimation<Color>(
                      Colors.purpleAccent,
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Loading Vibe...',
                    style: TextStyle(color: Colors.white54),
                  ),
                ],
              ),
      ),
    );
  }

  @override
  void dispose() {
    // Dispose the video controller when the widget is removed from the widget tree
    _controller.dispose();
    super.dispose();
  }
}
