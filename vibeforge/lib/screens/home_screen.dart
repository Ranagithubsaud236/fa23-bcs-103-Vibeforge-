// lib/screens/home_screen.dart
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';

import 'effects_screen.dart';
import 'local_music_list_screen.dart';
import 'mp4_converter_screen.dart';
// Removed the import for 'playlist_screen.dart'

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  int _currentIndex = 0; // Local Music will be the first tab
  String? _convertedFilePathForEffects;
  late AudioPlayer _sharedAudioPlayer;

  @override
  void initState() {
    super.initState();
    _tabController =
        TabController(length: 4, vsync: this, initialIndex: _currentIndex);
    _tabController.addListener(() {
      setState(() {
        _currentIndex = _tabController.index;
      });
    });
    _sharedAudioPlayer = AudioPlayer();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _sharedAudioPlayer.dispose();
    super.dispose();
  }

  void _handleApplyEffectsFromConverter(String? filePath) {
    setState(() {
      _convertedFilePathForEffects = filePath;
    });
    // Effects tab is now at index 2 (Local Music:0, Convert:1, Effects:2)
    _tabController.animateTo(2);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF1A1A2E), // Background of the Scaffold
      appBar: AppBar(
        // Strictly Black Background for the AppBar
        backgroundColor: Colors.black,
        elevation: 0, // No shadow for a flat look

        // Hamburger Icon on the left
        leading: Builder(
          builder: (BuildContext context) {
            return IconButton(
              icon: ShaderMask(
                shaderCallback: (bounds) {
                  return const LinearGradient(
                    colors: <Color>[
                      Color(0xFF8E2DE2), // Purple from VibeForge gradient
                      Color(
                          0xFF4A00E0), // Darker purple from VibeForge gradient
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ).createShader(bounds);
                },
                child: const Icon(Icons.menu,
                    size: 28, color: Colors.white), // Icon with gradient color
              ),
              onPressed: () {
                Scaffold.of(context).openDrawer(); // Opens the drawer
              },
            );
          },
        ),

        // Centered VibeForge Logo and Text
        title: Row(
          mainAxisSize: MainAxisSize.min, // Make row wrap its content
          children: [
            // VibeForge Logo (assuming logo.png in assets/)
            Image.asset(
              'assets/logo.png', // Path to your logo.png
              height: 35, // Adjust size as needed
              width: 35,
              errorBuilder: (context, error, stackTrace) => const Icon(
                  Icons.graphic_eq,
                  color: Colors.white,
                  size: 35), // Fallback if logo.png not found
            ),
            const SizedBox(width: 8), // Space between logo and text
            const Text(
              'VibeForge',
              style: TextStyle(
                color: Colors.white, // White text color
                fontWeight: FontWeight.bold,
                fontSize: 22, // Adjusted font size for AppBar
              ),
            ),
          ],
        ),
        centerTitle: true, // Center the title within the AppBar

        // No actions on the right side if not explicitly requested, maintaining symmetry
        actions: const [
          SizedBox(
              width:
                  50), // Balance the leading icon (approximate width of IconButton)
        ],
      ),
      drawer: Drawer(
        backgroundColor: const Color(0xFF1A1A2E),
        child: ListView(
          padding: EdgeInsets.zero,
          children: <Widget>[
            DrawerHeader(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Color(0xFF8E2DE2),
                    Color(0xFF4A00E0),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const CircleAvatar(
                    radius: 30,
                    backgroundColor: Colors.white70,
                    child: Icon(Icons.person, size: 40, color: Colors.black54),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Welcome, User!',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const Text(
                    'user@example.com',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),
            ListTile(
              leading: Icon(Icons.folder,
                  color: Colors.white70), // Icon for Local Music
              title: Text('Local Music', style: TextStyle(color: Colors.white)),
              onTap: () {
                Navigator.pop(context);
                _tabController.animateTo(0); // Navigate to Local Music tab
              },
            ),
            ListTile(
              leading: Icon(Icons.videocam,
                  color: Colors.white70), // Icon for Convert
              title: Text('Convert', style: TextStyle(color: Colors.white)),
              onTap: () {
                Navigator.pop(context);
                _tabController.animateTo(1); // Navigate to Convert tab
              },
            ),
            ListTile(
              leading:
                  Icon(Icons.tune, color: Colors.white70), // Icon for Effects
              title: Text('Effects', style: TextStyle(color: Colors.white)),
              onTap: () {
                Navigator.pop(context);
                _tabController.animateTo(2); // Navigate to Effects tab
              },
            ),
            ListTile(
              leading:
                  Icon(Icons.cloud, color: Colors.white70), // Icon for Online
              title: Text('Online', style: TextStyle(color: Colors.white)),
              onTap: () {
                Navigator.pop(context);
                _tabController.animateTo(3); // Navigate to Online tab
              },
            ),
            const Divider(color: Colors.white12),
            ListTile(
              leading: Icon(Icons.settings, color: Colors.white70),
              title: Text('Settings', style: TextStyle(color: Colors.white)),
              onTap: () {
                Navigator.pop(context);
                print('Settings tapped!');
              },
            ),
            ListTile(
              leading: Icon(Icons.info, color: Colors.white70),
              title: Text('About', style: TextStyle(color: Colors.white)),
              onTap: () {
                Navigator.pop(context);
                print('About tapped!');
              },
            ),
            const Divider(color: Colors.white12),
            ListTile(
              leading: Icon(Icons.logout, color: Colors.redAccent),
              title: Text('Logout', style: TextStyle(color: Colors.redAccent)),
              onTap: () {
                Navigator.pop(context);
                Navigator.of(context).pushReplacementNamed('/');
                print('Logout tapped!');
              },
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                LocalMusicListScreen(audioPlayer: _sharedAudioPlayer),
                MP4ConverterScreen(
                    onApplyEffects: _handleApplyEffectsFromConverter),
                EffectsScreen(initialFilePath: _convertedFilePathForEffects),
                const Center(
                  child: Text(
                    'Online Music features coming soon!',
                    style: TextStyle(color: Colors.white70, fontSize: 18),
                  ),
                ),
              ],
            ),
          ),
          // REMOVED: Non-functional mini-player container
          // Container(
          //   padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 10.0),
          //   decoration: BoxDecoration(
          //     color: Colors.black.withOpacity(0.7),
          //     borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          //     boxShadow: [
          //       BoxShadow(
          //         color: Colors.black.withOpacity(0.5),
          //         blurRadius: 10,
          //         spreadRadius: 2,
          //       ),
          //     ],
          //   ),
          //   child: Row(
          //     children: [
          //       const Icon(Icons.music_note, color: Colors.white70, size: 28),
          //       const SizedBox(width: 10),
          //       Expanded(
          //         child: Column(
          //           crossAxisAlignment: CrossAxisAlignment.start,
          //           mainAxisSize: MainAxisSize.min,
          //           children: const [
          //             Text(
          //               'Song Title',
          //               style: TextStyle(
          //                 color: Colors.white,
          //                 fontWeight: FontWeight.bold,
          //                 fontSize: 16,
          //               ),
          //               overflow: TextOverflow.ellipsis,
          //             ),
          //             Text(
          //               'Artist Name',
          //               style: TextStyle(
          //                 color: Colors.white54,
          //                 fontSize: 14,
          //               ),
          //               overflow: TextOverflow.ellipsis,
          //             ),
          //           ],
          //         ),
          //       ),
          //       IconButton(
          //         icon: const Icon(Icons.skip_previous, color: Colors.white),
          //         onPressed: () {
          //           print('Previous song');
          //         },
          //       ),
          //       IconButton(
          //         icon: const Icon(Icons.play_arrow, color: Colors.white, size: 36),
          //         onPressed: () {
          //           print('Play/Pause');
          //         },
          //       ),
          //       IconButton(
          //         icon: const Icon(Icons.skip_next, color: Colors.white),
          //         onPressed: () {
          //           print('Next song');
          //         },
          //       ),
          //     ],
          //   ),
          // ),
        ],
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (index) {
          setState(() {
            _currentIndex = index;
            _tabController.animateTo(index);
          });
        },
        backgroundColor: const Color(0xFF121212),
        selectedItemColor: const Color(0xFF8E2DE2),
        unselectedItemColor: Colors.white54,
        type: BottomNavigationBarType.fixed,
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.folder),
            label: 'Local Music',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.videocam),
            label: 'Convert',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.tune),
            label: 'Effects',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.cloud),
            label: 'Online',
          ),
        ],
      ),
    );
  }
}
