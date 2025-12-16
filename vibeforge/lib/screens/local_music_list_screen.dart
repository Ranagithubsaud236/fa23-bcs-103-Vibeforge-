// lib/screens/local_music_list_screen.dart
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:permission_handler/permission_handler.dart';

import 'music_player_detail_screen.dart';

class LocalMusicListScreen extends StatefulWidget {
  final AudioPlayer audioPlayer;

  const LocalMusicListScreen({super.key, required this.audioPlayer});

  @override
  State<LocalMusicListScreen> createState() => _LocalMusicListScreenState();
}

class _LocalMusicListScreenState extends State<LocalMusicListScreen> {
  final OnAudioQuery _audioQuery = OnAudioQuery();
  List<SongModel> _songs = [];
  bool _isLoading = true;
  String _message = 'Loading songs...';
  int? _currentPlayingIndex;

  @override
  void initState() {
    super.initState();
    _checkAndRequestPermissions();
    // Listen to player state stream to update UI (playing song highlight)
    widget.audioPlayer.playerStateStream.listen((playerState) {
      if (playerState.processingState == ProcessingState.completed) {
        setState(() => _currentPlayingIndex = null);
      }
      // Trigger a rebuild to update the play/pause icons and highlights
      setState(() {});
    });
  }

  Future<void> _checkAndRequestPermissions() async {
    var status = await Permission.storage.request();
    if (status.isGranted) {
      _querySongs();
    } else {
      setState(() {
        _isLoading = false;
        _message = 'Storage permission denied. Cannot access music files.';
      });
      if (status.isPermanentlyDenied) {
        // Offer to open app settings if permission is permanently denied
        _showPermissionDeniedDialog();
      }
    }
  }

  void _showPermissionDeniedDialog() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text("Permission Denied"),
          content: const Text(
              "Storage permission is permanently denied. Please enable it from app settings to access music."),
          actions: <Widget>[
            TextButton(
              child: const Text("Cancel"),
              onPressed: () {
                Navigator.of(context).pop();
              },
            ),
            TextButton(
              child: const Text("Open Settings"),
              onPressed: () {
                openAppSettings(); // Opens app settings
                Navigator.of(context).pop();
              },
            ),
          ],
        );
      },
    );
  }

  Future<void> _querySongs() async {
    setState(() {
      _isLoading = true;
      _message = 'Fetching songs...';
    });
    try {
      List<SongModel> songs = await _audioQuery.querySongs(
        sortType: null,
        orderType: OrderType.ASC_OR_SMALLER,
        uriType: UriType.EXTERNAL,
        ignoreCase: true,
      );
      setState(() {
        _songs = songs;
        _isLoading = false;
        if (_songs.isEmpty) {
          _message = 'No songs found on your device.';
        }
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
        _message = 'Error fetching songs: $e';
      });
      print('Error querying songs: $e');
    }
  }

  void _playSong(int index) async {
    try {
      if (index >= 0 && index < _songs.length) {
        final song = _songs[index];
        setState(() {
          _currentPlayingIndex = index;
        });
        // Navigate to the detail screen before playing
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => MusicPlayerDetailScreen(
              song: song,
              audioPlayer: widget.audioPlayer,
              songs: _songs, // Pass the entire list of songs
              initialIndex: index, // Pass the current song's index
            ),
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error playing song: $e')),
      );
    }
  }

  void _stopSong() async {
    await widget.audioPlayer.stop();
    setState(() {
      _currentPlayingIndex = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Local Music',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.deepPurple,
        elevation: 0,
        centerTitle: true,
      ),
      backgroundColor: Colors.deepPurple[900], // Dark background for the app
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                children: [
                  Text(
                    'Your personal music library',
                    style: TextStyle(
                        color: Colors.white.withOpacity(0.8), fontSize: 16),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 10),
                  ElevatedButton.icon(
                    onPressed: _querySongs,
                    icon: const Icon(Icons.refresh, color: Colors.white),
                    label: const Text(
                      'Refresh Songs',
                      style: TextStyle(color: Colors.white),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.deepPurpleAccent,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 20, vertical: 12),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: _isLoading
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const CircularProgressIndicator(
                              color: Colors.purpleAccent),
                          const SizedBox(height: 20),
                          Text(
                            _message,
                            style: const TextStyle(color: Colors.white70),
                          ),
                        ],
                      ),
                    )
                  : _songs.isEmpty
                      ? Center(
                          child: Text(
                            _message,
                            style: const TextStyle(color: Colors.white70),
                          ),
                        )
                      : ListView.builder(
                          itemCount: _songs.length,
                          itemBuilder: (context, index) {
                            final song = _songs[index];
                            final isPlaying = _currentPlayingIndex == index;
                            return Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16.0, vertical: 8.0),
                              child: Card(
                                color: isPlaying
                                    ? Colors.deepPurple[700]
                                    : Colors.deepPurple[800],
                                elevation: isPlaying ? 8 : 4,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(15),
                                ),
                                child: InkWell(
                                  onTap: () => _playSong(index),
                                  borderRadius: BorderRadius.circular(15),
                                  child: Padding(
                                    padding: const EdgeInsets.all(16.0),
                                    child: Row(
                                      children: [
                                        Icon(
                                          isPlaying
                                              ? Icons.audiotrack
                                              : Icons.music_note,
                                          color: isPlaying
                                              ? Colors.purpleAccent
                                              : Colors.white70,
                                          size: 30,
                                        ),
                                        const SizedBox(width: 15),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                song.title,
                                                style: TextStyle(
                                                  color: isPlaying
                                                      ? Colors.white
                                                      : Colors.white,
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 16,
                                                ),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                song.artist ?? "Unknown Artist",
                                                style: TextStyle(
                                                  color: isPlaying
                                                      ? Colors.white70
                                                      : Colors.white54,
                                                  fontSize: 14,
                                                ),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ],
                                          ),
                                        ),
                                        Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            // Play/Pause button for the list item itself
                                            IconButton(
                                              icon: Icon(
                                                isPlaying &&
                                                        widget.audioPlayer
                                                            .playerState.playing
                                                    ? Icons.pause_circle_filled
                                                    : Icons.play_circle_filled,
                                                color: Colors.purpleAccent,
                                                size: 35, // Larger icon
                                              ),
                                              onPressed: () {
                                                if (isPlaying &&
                                                    widget.audioPlayer
                                                        .playerState.playing) {
                                                  widget.audioPlayer.pause();
                                                } else {
                                                  _playSong(
                                                      index); // Re-play or continue
                                                }
                                              },
                                            ),
                                            if (widget.audioPlayer.playerState
                                                    .playing &&
                                                isPlaying)
                                              IconButton(
                                                icon: const Icon(
                                                    Icons.stop_circle,
                                                    color: Colors.redAccent,
                                                    size: 35), // Larger icon
                                                onPressed: _stopSong,
                                              ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }
}
