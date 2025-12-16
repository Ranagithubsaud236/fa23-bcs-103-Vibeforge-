import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:lottie/lottie.dart'; // Import the Lottie package
import 'package:on_audio_query/on_audio_query.dart';
import 'package:rxdart/rxdart.dart'; // Import rxdart for Rx.combineLatest2

class MusicPlayerDetailScreen extends StatefulWidget {
  final SongModel song;
  final AudioPlayer audioPlayer;
  // New: Pass the list of songs and the current index for next/previous functionality
  final List<SongModel> songs;
  final int initialIndex;

  const MusicPlayerDetailScreen({
    super.key,
    required this.song,
    required this.audioPlayer,
    required this.songs, // Added
    required this.initialIndex, // Added
  });

  @override
  State<MusicPlayerDetailScreen> createState() =>
      _MusicPlayerDetailScreenState();
}

class _MusicPlayerDetailScreenState extends State<MusicPlayerDetailScreen>
    with SingleTickerProviderStateMixin {
  // Lottie animation controller
  late AnimationController _lottieController;

  // Track if a song is loaded and playing for Lottie animation visibility
  bool _isSongPlaying = false;

  // Track the current song index within the provided list
  late int _currentSongIndex;

  @override
  void initState() {
    super.initState();
    // Initialize Lottie controller
    _lottieController = AnimationController(vsync: this);
    // Set initial song index
    _currentSongIndex = widget.initialIndex;

    // Load and play song if song data is valid
    if (widget.song.data?.isNotEmpty ?? false) {
      _loadAndPlaySong(widget.song);
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Cannot play: Song data is missing or invalid.'),
            backgroundColor: Colors.red,
          ),
        );
      });
    }

    // Listen to audio player state changes to update UI and Lottie animation
    widget.audioPlayer.playerStateStream.listen((playerState) {
      final playing = playerState.playing;
      final processingState = playerState.processingState;

      setState(() {
        _isSongPlaying = playing &&
            (processingState == ProcessingState.ready ||
                processingState == ProcessingState.buffering);
      });

      // Control Lottie animation based on audio player state
      if (_isSongPlaying && !_lottieController.isAnimating) {
        _lottieController.repeat(); // Loop the animation when playing
      } else if (!_isSongPlaying && _lottieController.isAnimating) {
        _lottieController.stop(); // Stop animation when not playing
      }

      // Automatically move to the next song when the current one completes
      if (processingState == ProcessingState.completed) {
        _playNextSong();
      }
    });
  }

  Future<void> _loadAndPlaySong(SongModel song) async {
    try {
      // Stop any previously playing song before loading a new one
      await widget.audioPlayer.stop();
      // Set the audio source to the song's file path
      await widget.audioPlayer.setFilePath(song.data!);
      // Start playing the song
      await widget.audioPlayer.play();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error loading or playing song: $e')),
      );
      print('Error loading or playing song: $e');
      setState(() {
        _isSongPlaying = false; // Reset playing state on error
      });
      _lottieController.stop(); // Stop Lottie animation on error
    }
  }

  void _playNextSong() {
    if (_currentSongIndex < widget.songs.length - 1) {
      setState(() {
        _currentSongIndex++;
      });
      _loadAndPlaySong(widget.songs[_currentSongIndex]);
    } else {
      // Handle end of playlist, e.g., stop, loop, or go to first song
      widget.audioPlayer.stop();
      setState(() {
        _isSongPlaying = false;
        _lottieController.stop();
      });
      // Optionally, loop to the beginning:
      // setState(() {
      //   _currentSongIndex = 0;
      // });
      // _loadAndPlaySong(widget.songs[_currentSongIndex]);
    }
  }

  void _playPreviousSong() {
    if (_currentSongIndex > 0) {
      setState(() {
        _currentSongIndex--;
      });
      _loadAndPlaySong(widget.songs[_currentSongIndex]);
    } else {
      // Handle beginning of playlist, e.g., stop, loop to last song
      widget.audioPlayer.stop();
      setState(() {
        _isSongPlaying = false;
        _lottieController.stop();
      });
      // Optionally, loop to the end:
      // setState(() {
      //   _currentSongIndex = widget.songs.length - 1;
      // });
      // _loadAndPlaySong(widget.songs[_currentSongIndex]);
    }
  }

  @override
  void dispose() {
    _lottieController.dispose(); // Dispose Lottie controller
    super.dispose();
  }

  String _formatDuration(Duration? duration) {
    if (duration == null) return '0:00';
    String twoDigits(int n) => n.toString().padLeft(2, "0");
    String twoDigitMinutes = twoDigits(duration.inMinutes.remainder(60));
    String twoDigitSeconds = twoDigits(duration.inSeconds.remainder(60));
    return "${twoDigits(duration.inHours)}:$twoDigitMinutes:$twoDigitSeconds"
        .replaceFirst('00:', ''); // Remove hours if zero
  }

  @override
  Widget build(BuildContext context) {
    // Get the current song being displayed, considering updates from next/previous
    final currentDisplaySong = widget.songs[_currentSongIndex];

    return Scaffold(
      backgroundColor:
          Colors.deepPurple[900], // Dark background for detail screen
      // Removed AppBar
      body: Stack(
        // Use Stack to position the back button freely
        children: [
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Album Art / Placeholder (now contains the Lottie animation)
                  Container(
                    width: MediaQuery.of(context).size.width * 0.7,
                    height: MediaQuery.of(context).size.width * 0.7,
                    decoration: BoxDecoration(
                      color: Colors.deepPurple[700],
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.3),
                          blurRadius: 15,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Stack(
                      // Use Stack to layer the Lottie animation and album art
                      alignment: Alignment.center,
                      children: [
                        // Background album art or default music note icon
                        QueryArtworkWidget(
                          id: currentDisplaySong.id, // Use currentDisplaySong
                          type: ArtworkType.AUDIO,
                          artworkBorder: BorderRadius.circular(20),
                          nullArtworkWidget: Icon(
                            Icons.music_note,
                            size: 100,
                            color: Colors.purpleAccent.withOpacity(0.5),
                          ),
                        ),
                        // Lottie Animation placed here
                        Visibility(
                          visible:
                              _isSongPlaying, // Only show when song is playing
                          child: Lottie.asset(
                            'assets/music_player.json', // Your Lottie animation file
                            controller: _lottieController,
                            onLoaded: (composition) {
                              // Set the duration of the controller once the Lottie file is loaded
                              _lottieController.duration = composition.duration;
                              // Ensure it starts playing if music is already active when loaded
                              if (_isSongPlaying) {
                                _lottieController.repeat();
                              }
                            },
                            height: MediaQuery.of(context).size.width *
                                0.6, // Adjust size to fit container
                            width: MediaQuery.of(context).size.width *
                                0.6, // Adjust size to fit container
                            fit: BoxFit.contain, // Ensure the animation fits
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 40),
                  // Song Title (displayed below the animation/album art)
                  Text(
                    currentDisplaySong.title, // Use currentDisplaySong
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    currentDisplaySong.artist ??
                        "Unknown Artist", // Use currentDisplaySong
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.7),
                      fontSize: 18,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 40),
                  // Seek Bar
                  StreamBuilder<DurationState>(
                    stream: widget.audioPlayer.durationState,
                    builder: (context, snapshot) {
                      final durationState = snapshot.data;
                      final position = durationState?.position ?? Duration.zero;
                      final duration = durationState?.duration ?? Duration.zero;

                      return Column(
                        children: [
                          SliderTheme(
                            data: SliderTheme.of(context).copyWith(
                              trackHeight: 4.0,
                              thumbShape: const RoundSliderThumbShape(
                                  enabledThumbRadius: 8.0),
                              overlayShape: const RoundSliderOverlayShape(
                                  overlayRadius: 16.0),
                              activeTrackColor: Colors.purpleAccent,
                              inactiveTrackColor: Colors.white30,
                              thumbColor: Colors.purpleAccent,
                              overlayColor:
                                  Colors.purpleAccent.withOpacity(0.2),
                            ),
                            child: Slider(
                              min: 0.0,
                              max: duration.inMilliseconds.toDouble(),
                              // Clamp the value to ensure it's within min and max
                              value: position.inMilliseconds.toDouble().clamp(
                                    0.0,
                                    duration.inMilliseconds.toDouble(),
                                  ),
                              onChanged: (value) {
                                widget.audioPlayer.seek(
                                    Duration(milliseconds: value.toInt()));
                              },
                            ),
                          ),
                          Padding(
                            padding:
                                const EdgeInsets.symmetric(horizontal: 16.0),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  _formatDuration(position),
                                  style: const TextStyle(color: Colors.white70),
                                ),
                                Text(
                                  _formatDuration(duration),
                                  style: const TextStyle(color: Colors.white70),
                                ),
                              ],
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 40),
                  // Playback Controls
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      // Previous button
                      IconButton(
                        icon: const Icon(Icons.skip_previous,
                            color: Colors.white, size: 48),
                        onPressed:
                            _playPreviousSong, // Call previous song function
                      ),
                      // Play/Pause/Replay button
                      StreamBuilder<PlayerState>(
                        stream: widget.audioPlayer.playerStateStream,
                        builder: (context, snapshot) {
                          final playerState = snapshot.data;
                          final processingState = playerState?.processingState;
                          final playing = playerState?.playing;

                          if (processingState == ProcessingState.loading ||
                              processingState == ProcessingState.buffering) {
                            return const CircularProgressIndicator(
                                color: Colors.purpleAccent);
                          } else if (playing != true) {
                            return IconButton(
                              icon: const Icon(Icons.play_circle_filled,
                                  color: Colors.purpleAccent,
                                  size: 72), // Larger icon
                              onPressed: () {
                                widget.audioPlayer.play();
                                _lottieController
                                    .repeat(); // Start Lottie animation
                              },
                            );
                          } else if (processingState !=
                              ProcessingState.completed) {
                            return IconButton(
                              icon: const Icon(Icons.pause_circle_filled,
                                  color: Colors.purpleAccent,
                                  size: 72), // Larger icon
                              onPressed: () {
                                widget.audioPlayer.pause();
                                _lottieController
                                    .stop(); // Stop Lottie animation
                              },
                            );
                          } else {
                            return IconButton(
                              icon: const Icon(Icons.replay_circle_filled,
                                  color: Colors.purpleAccent,
                                  size: 72), // Larger icon
                              onPressed: () {
                                widget.audioPlayer.seek(Duration.zero);
                                _lottieController
                                    .repeat(); // Start Lottie animation
                              },
                            );
                          }
                        },
                      ),
                      // Next button
                      IconButton(
                        icon: const Icon(Icons.skip_next,
                            color: Colors.white, size: 48),
                        onPressed: _playNextSong, // Call next song function
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          // Custom Back Button at top-left
          Positioned(
            top: 16.0, // Adjust padding from top
            left: 16.0, // Adjust padding from left
            child: SafeArea(
              // Ensure it's not obscured by device notches
              child: IconButton(
                icon: const Icon(Icons.arrow_back,
                    color: Colors.white, size: 30), // White arrow
                onPressed: () {
                  Navigator.pop(context);
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// Helper class for duration state
class DurationState {
  const DurationState({
    this.position = Duration.zero,
    this.bufferedPosition = Duration.zero,
    this.duration = Duration.zero,
  });
  final Duration position;
  final Duration bufferedPosition;
  final Duration duration;
}

// Extend AudioPlayer to include durationStateStream
extension on AudioPlayer {
  Stream<DurationState> get durationState =>
      Rx.combineLatest2<Duration, Duration?, DurationState>(
          positionStream,
          durationStream,
          (position, duration) => DurationState(
                position: position,
                duration: duration ?? Duration.zero,
              ));
}
