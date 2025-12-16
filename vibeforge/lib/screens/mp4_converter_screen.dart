// lib/screens/mp4_converter_screen.dart
import 'dart:io';
import 'dart:ui'; // For ImageFilter.blur, though no longer used for main layout

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:just_audio/just_audio.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';

// --- DottedBorderContainer (copied from effects_screen.dart for consistency) ---
class DottedBorderContainer extends StatelessWidget {
  final Widget child;
  final Color borderColor;
  final double strokeWidth;
  final List<double> dashPattern;
  final BorderRadius borderRadius;

  const DottedBorderContainer({
    super.key,
    required this.child,
    this.borderColor = Colors.black,
    this.strokeWidth = 1.0,
    this.dashPattern = const [5, 5],
    required this.borderRadius,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _DottedBorderPainter(
        borderColor: borderColor,
        strokeWidth: strokeWidth,
        dashPattern: dashPattern,
        borderRadius: borderRadius,
      ),
      child: child,
    );
  }
}

class _DottedBorderPainter extends CustomPainter {
  final Color borderColor;
  final double strokeWidth;
  final List<double> dashPattern;
  final BorderRadius borderRadius;

  _DottedBorderPainter({
    required this.borderColor,
    required this.strokeWidth,
    required this.dashPattern,
    required this.borderRadius,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..color = borderColor
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke;

    final RRect outerRect = borderRadius.toRRect(Offset.zero & size);
    final Path path = Path()..addRRect(outerRect);

    Path dashedPath = Path();
    double currentLength = 0;
    for (PathMetric metric in path.computeMetrics()) {
      while (currentLength < metric.length) {
        double dash = dashPattern[0];
        double gap = dashPattern.length > 1 ? dashPattern[1] : dashPattern[0];
        if (currentLength + dash < metric.length) {
          dashedPath.addPath(
            metric.extractPath(currentLength, currentLength + dash),
            Offset.zero,
          );
        } else {
          dashedPath.addPath(
            metric.extractPath(currentLength, metric.length),
            Offset.zero,
          );
        }
        currentLength += dash + gap;
      }
      currentLength = 0; // Reset for next contour if any
    }
    canvas.drawPath(dashedPath, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) {
    return false;
  }
}
// --- End DottedBorderContainer ---

// Callback function type for when 'Apply Effects' is chosen
typedef OnApplyEffectsCallback = void Function(String? filePath);

class MP4ConverterScreen extends StatefulWidget {
  final OnApplyEffectsCallback onApplyEffects;

  const MP4ConverterScreen({super.key, required this.onApplyEffects});

  @override
  State<MP4ConverterScreen> createState() => _MP4ConverterScreenState();
}

class _MP4ConverterScreenState extends State<MP4ConverterScreen> {
  String? _selectedVideoPath;
  String? _outputFileName;
  double _conversionProgress = 0.0;
  bool _isConverting = false;
  String _conversionMessage = 'Select a video to convert to MP3.';
  String? _lastSavedFilePath; // To store the actual path for preview

  final TextEditingController _outputFileNameController =
      TextEditingController();
  late AudioPlayer _audioPlayer; // AudioPlayer instance
  bool _isShowingPreview = false; // NEW: Controls visibility of preview area

  @override
  void initState() {
    super.initState();
    _audioPlayer = AudioPlayer(); // Initialize AudioPlayer
    _audioPlayer.playerStateStream.listen((playerState) {
      final isPlayingOrLoading = playerState.playing ||
          playerState.processingState == ProcessingState.loading ||
          playerState.processingState == ProcessingState.buffering;
      if (mounted && _isShowingPreview != isPlayingOrLoading) {
        setState(() {
          _isShowingPreview = isPlayingOrLoading;
        });
      }
    });
  }

  @override
  void dispose() {
    _outputFileNameController.dispose();
    _audioPlayer.dispose(); // Dispose AudioPlayer
    super.dispose();
  }

  Future<void> _pickVideo() async {
    await _audioPlayer.stop();
    setState(() {
      _isShowingPreview = false; // Hide preview when new video is picked
      _outputFileNameController.clear(); // Clear old name when picking new file
    });

    var status = await Permission.storage.request();
    if (!status.isGranted) {
      _showSnackBar(
          'Storage permission denied. Please grant permission in settings.',
          Colors.red);
      openAppSettings();
      return;
    }

    final ImagePicker picker = ImagePicker();
    final XFile? video = await picker.pickVideo(source: ImageSource.gallery);

    if (video != null) {
      setState(() {
        _selectedVideoPath = video.path;
        String videoName = video.name;
        _outputFileName =
            videoName.replaceAll(RegExp(r'\.[^.]*$'), '') + '.mp3';
        _outputFileNameController.text = _outputFileName!;
        _conversionMessage = 'Ready to Convert!';
        _conversionProgress = 0.0;
        _isConverting = false;
        _lastSavedFilePath =
            null; // Reset last saved path on new video selection
      });
    } else {
      _showSnackBar('Video selection cancelled.', Colors.orange);
      setState(() {
        _conversionMessage = 'Video selection cancelled.';
      });
    }
  }

  Future<void> _convertVideoToMp3() async {
    if (_selectedVideoPath == null) {
      _showSnackBar('Please select a video first!', Colors.orange);
      return;
    }

    if (_outputFileNameController.text.isEmpty) {
      _showSnackBar('Please enter an output file name.', Colors.orange);
      return;
    }
    String desiredOutputName = _outputFileNameController.text;
    if (!desiredOutputName.toLowerCase().endsWith('.mp3')) {
      desiredOutputName += '.mp3';
    }

    setState(() {
      _isConverting = true;
      _conversionProgress = 0.0;
      _conversionMessage = 'Converting "$desiredOutputName"...';
      _isShowingPreview = false; // Hide preview during conversion
    });

    for (int i = 0; i <= 10; i++) {
      await Future.delayed(const Duration(milliseconds: 300));
      if (!mounted) return;
      setState(() {
        _conversionProgress = i / 10.0;
        _conversionMessage =
            'Converting... ${(_conversionProgress * 100).toInt()}%';
      });
    }

    if (!mounted) return;
    setState(() {
      _isConverting = false;
      _conversionProgress = 1.0;
      _outputFileName = desiredOutputName;
      _conversionMessage = 'Conversion successful! Output: $_outputFileName';
      _showSnackBar('Conversion successful!', Colors.green);
      _lastSavedFilePath = _selectedVideoPath; // This is still a simulation
    });
  }

  Future<void> _saveConvertedFileLocally() async {
    if (_outputFileName == null ||
        _selectedVideoPath == null ||
        _conversionProgress < 1.0) {
      _showSnackBar('Please convert a video first!', Colors.orange);
      return;
    }

    var status = await Permission.storage.request();
    if (!status.isGranted) {
      _showSnackBar('Storage permission denied. Cannot save file.', Colors.red);
      openAppSettings();
      return;
    }

    final baseExternalDir = await getExternalStorageDirectory();
    if (baseExternalDir == null) {
      _showSnackBar(
          'Could not get external storage directory. Check permissions or device storage.',
          Colors.red);
      return;
    }

    final String packageName = await getApplicationId();
    final rootStorage = baseExternalDir.path.split('/Android').first;
    final mediaPath = '$rootStorage/Android/media/$packageName';
    final vibeForgeMediaDir = Directory('$mediaPath/VibeForge');

    if (!await vibeForgeMediaDir.exists()) {
      try {
        await vibeForgeMediaDir.create(recursive: true);
      } catch (e) {
        _showSnackBar(
            'Error creating Android/media/VibeForge folder: $e', Colors.red);
        return;
      }
    }

    final savePath = '${vibeForgeMediaDir.path}/$_outputFileName';

    try {
      final File dummyFile = File(savePath);
      // Simulate file copy as actual FFmpeg conversion is not implemented here
      if (File(_selectedVideoPath!).existsSync()) {
        // In a real app, this would be the actual converted MP3
        // For simulation, we just copy the original video as a placeholder
        await File(_selectedVideoPath!).copy(savePath);
      } else {
        await dummyFile.writeAsString(
            'This is a simulated MP3 content for $_outputFileName');
      }

      setState(() {
        _lastSavedFilePath = savePath;
      });
      _showSuccessDialog(savePath, packageName);
    } catch (e) {
      _showSnackBar(
          'Error saving file: $e. Remember "Manage all files" access and check the path in file manager.',
          Colors.red);
    }
  }

  Future<String> getApplicationId() async {
    final packageInfo = await PackageInfo.fromPlatform();
    return packageInfo.packageName;
  }

  Future<void> _previewFile() async {
    if (_lastSavedFilePath == null) {
      _showSnackBar('No file available to preview. Please convert/save first.',
          Colors.orange);
      return;
    }

    final File file = File(_lastSavedFilePath!);
    if (!await file.exists()) {
      _showSnackBar(
          'File not found at $_lastSavedFilePath. It might not have been truly saved or was deleted.',
          Colors.red);
      return;
    }

    try {
      if (_audioPlayer.playing) {
        await _audioPlayer.pause();
      } else {
        await _audioPlayer.setFilePath(_lastSavedFilePath!);
        await _audioPlayer.play();
      }
    } on PlayerException catch (e) {
      _showSnackBar(
          'Error playing file: ${e.message}. Ensure it is a valid audio file.',
          Colors.red);
    } catch (e) {
      _showSnackBar('Error trying to preview file: $e', Colors.red);
    }
  }

  void _showSnackBar(String message, Color color) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: color,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  void _showSuccessDialog(String savedPath, String packageName) {
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          backgroundColor: const Color(0xFF1A1A2E),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
          title: const Text(
            'File Saved Successfully!',
            style: TextStyle(
                color: Colors.greenAccent, fontWeight: FontWeight.bold),
          ),
          content: SingleChildScrollView(
            child: ListBody(
              children: <Widget>[
                const Text(
                  'Your simulated MP3 has been saved to:',
                  style: TextStyle(color: Colors.white70, fontSize: 16),
                ),
                const SizedBox(height: 10),
                Text(
                  savedPath,
                  style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 14),
                ),
              ],
            ),
          ),
          actions: <Widget>[
            TextButton(
              child: const Text('OK',
                  style: TextStyle(color: Colors.purpleAccent, fontSize: 16)),
              onPressed: () {
                Navigator.of(context).pop();
              },
            ),
          ],
        );
      },
    );
  }

  String _formatDuration(Duration duration) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    final minutes = twoDigits(duration.inMinutes.remainder(60));
    final seconds = twoDigits(duration.inSeconds.remainder(60));
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        // Animated Gradient Background - UPDATED TO MATCH EFFECTS_SCREEN COLORS
        width: double.infinity, // Ensure it fills the width
        height: double.infinity, // Ensure it fills the height
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [
              Color(0xFF1A1A2E), // Dark background base
              Color(0xFF2C0B52), // Deeper purple hint
              Color(0xFF4A00E0), // Darker purple
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: SingleChildScrollView(
          padding:
              const EdgeInsets.all(20.0), // Added padding for overall layout
          child: Column(
            crossAxisAlignment: CrossAxisAlignment
                .center, // Aligns children to center horizontally
            children: [
              const SizedBox(height: 30), // Space after custom app bar

              const Text(
                'MP4 to MP3 Converter',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: 30),

              // Video Selection Area with Dotted Border
              _buildVideoSelectionArea(), // Now returns DottedBorderContainer

              if (_selectedVideoPath != null) ...[
                const SizedBox(height: 30),
                _buildFileNameInput(),
                const SizedBox(height: 20),
                _buildProgressBar(),
                const SizedBox(height: 5),
                Text(_conversionMessage,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        color: Colors.white.withOpacity(0.8), fontSize: 14)),
                const SizedBox(height: 25),
                _buildConvertButton(),
                const SizedBox(height: 20),
                _buildSaveAndPreviewButtons(),
              ],
              const SizedBox(height: 25),
              if (_isShowingPreview) _buildPreviewPlayer(),
            ],
          ),
        ),
      ),
    );
  }

  // --- PRO MODE UI HELPER WIDGETS ---
  // Modified to return DottedBorderContainer wrapping the content
  Widget _buildVideoSelectionArea() {
    return GestureDetector(
      onTap: _isConverting ? null : _pickVideo,
      child: DottedBorderContainer(
        borderColor: Colors.white70,
        strokeWidth: 2,
        dashPattern: const [6, 3],
        borderRadius: BorderRadius.circular(20),
        child: Container(
          width: double.infinity, // Occupy full width
          padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.05), // Light transparent fill
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.video_library, // Changed icon to video specific
                  size: 80,
                  color: Colors.purpleAccent), // Audio track icon
              const SizedBox(height: 10),
              Text(
                _selectedVideoPath != null
                    ? 'Selected: ${_selectedVideoPath!.split('/').last}'
                    : 'Select any video file',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 18,
                  color: _selectedVideoPath != null
                      ? Colors.white
                      : Colors.white70,
                  fontWeight: _selectedVideoPath != null
                      ? FontWeight.bold
                      : FontWeight.normal,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFileNameInput() {
    return TextField(
      controller: _outputFileNameController,
      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w500),
      decoration: InputDecoration(
        hintText: 'Enter output file name...',
        hintStyle: TextStyle(color: Colors.white.withOpacity(0.5)),
        prefixIcon: Icon(Icons.edit, color: Colors.white.withOpacity(0.7)),
        filled: true,
        fillColor:
            Colors.white.withOpacity(0.1), // Adjusted to match effects_screen
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: const BorderSide(
              color: Colors.purpleAccent,
              width: 2), // Adjusted to match effects_screen
        ),
      ),
    );
  }

  Widget _buildProgressBar() {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      height: _isConverting ? 10 : 0,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: LinearProgressIndicator(
          value: _conversionProgress,
          backgroundColor: Colors.white.withOpacity(0.1),
          valueColor: const AlwaysStoppedAnimation<Color>(Colors.purpleAccent),
        ),
      ),
    );
  }

  Widget _buildConvertButton() {
    return ElevatedButton.icon(
      onPressed: _isConverting ? null : _convertVideoToMp3,
      icon: _isConverting
          ? Container(
              width: 20,
              height: 20,
              child: const CircularProgressIndicator(
                  strokeWidth: 2.5, color: Colors.white))
          : const Icon(Icons.transform_rounded, color: Colors.white),
      label: Text(_isConverting ? 'CONVERTING...' : 'CONVERT',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
      style: ElevatedButton.styleFrom(
        padding: const EdgeInsets.symmetric(vertical: 16),
        backgroundColor: Colors.purpleAccent,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(
            borderRadius:
                BorderRadius.circular(25)), // Adjusted to match effects_screen
        elevation: 8,
        shadowColor: Colors.purpleAccent.withOpacity(0.5),
      ),
    );
  }

  Widget _buildSaveAndPreviewButtons() {
    return Row(
      children: [
        Expanded(
          child: ElevatedButton.icon(
            onPressed: _isConverting || _conversionProgress < 1.0
                ? null
                : _saveConvertedFileLocally,
            icon: const Icon(Icons.download_done_rounded, color: Colors.white),
            label: const Text('SAVE'),
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(
                  vertical: 15), // Adjusted to match effects_screen
              backgroundColor: Colors.green, // Adjusted to match effects_screen
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(
                      25)), // Adjusted to match effects_screen
              elevation: 5,
            ),
          ),
        ),
        const SizedBox(width: 15), // Adjusted to match effects_screen
        Expanded(
          child: ElevatedButton.icon(
            onPressed: _isConverting || _lastSavedFilePath == null
                ? null
                : _previewFile,
            icon: Icon(
                _audioPlayer.playing
                    ? Icons.pause_rounded
                    : Icons.play_arrow_rounded,
                color: Colors.white),
            label: const Text('PREVIEW'),
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(
                  vertical: 15), // Adjusted to match effects_screen
              backgroundColor:
                  Colors.blueAccent, // Adjusted to match effects_screen
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(
                      25)), // Adjusted to match effects_screen
              elevation: 5,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPreviewPlayer() {
    return Container(
      padding: const EdgeInsets.all(20), // Adjusted to match effects_screen
      margin:
          const EdgeInsets.only(top: 20), // Added margin from effects_screen
      decoration: BoxDecoration(
        color:
            Colors.black.withOpacity(0.3), // Adjusted to match effects_screen
        borderRadius:
            BorderRadius.circular(15), // Adjusted to match effects_screen
      ),
      child: Column(
        children: [
          const Text(
            'PREVIEW WILL BE PLAYED HERE',
            style: TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 20),
          StreamBuilder<PlayerState>(
            stream: _audioPlayer.playerStateStream,
            builder: (context, snapshot) {
              final playerState = snapshot.data;
              final isPlaying = playerState?.playing ?? false;
              final processingState = playerState?.processingState;

              if (processingState == ProcessingState.loading ||
                  processingState == ProcessingState.buffering) {
                return const CircularProgressIndicator(
                    color: Colors.purpleAccent);
              } else {
                return Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                      icon: Icon(
                          isPlaying
                              ? Icons.pause_circle_filled
                              : Icons.play_circle_fill,
                          color: Colors.white,
                          size: 50), // Adjusted to match effects_screen
                      onPressed: _previewFile,
                    ),
                    const SizedBox(width: 20),
                    IconButton(
                      icon: const Icon(
                          Icons.stop_circle, // Adjusted to match effects_screen
                          color: Colors.redAccent,
                          size: 50), // Adjusted to match effects_screen
                      onPressed: () => _audioPlayer.stop(),
                    ),
                  ],
                );
              }
            },
          ),
          const SizedBox(height: 10),
          StreamBuilder<Duration?>(
            stream: _audioPlayer.durationStream,
            builder: (context, snapshot) {
              final duration = snapshot.data ?? Duration.zero;
              return StreamBuilder<Duration>(
                stream: _audioPlayer.positionStream,
                builder: (context, snapshot) {
                  var position = snapshot.data ?? Duration.zero;
                  if (position > duration) position = duration;
                  return Column(
                    children: [
                      SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          activeTrackColor: Colors.purpleAccent,
                          inactiveTrackColor: Colors
                              .white38, // Adjusted to match effects_screen
                          thumbColor: Colors.white,
                          overlayColor: Colors.purpleAccent.withOpacity(
                              0.2), // Adjusted to match effects_screen
                          thumbShape: const RoundSliderThumbShape(
                              enabledThumbRadius:
                                  8.0), // Adjusted to match effects_screen
                          overlayShape: const RoundSliderOverlayShape(
                              overlayRadius:
                                  16.0), // Adjusted to match effects_screen
                        ),
                        child: Slider(
                          min: 0.0,
                          max: duration.inMilliseconds
                              .toDouble(), // Removed +1 as it's not needed for max
                          value: position.inMilliseconds
                              .toDouble()
                              .clamp(0.0, duration.inMilliseconds.toDouble()),
                          onChanged: (value) => _audioPlayer
                              .seek(Duration(milliseconds: value.toInt())),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal:
                                8.0), // Adjusted to match effects_screen
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(_formatDuration(position),
                                style: const TextStyle(
                                    color: Colors.white70, fontSize: 12)),
                            Text(_formatDuration(duration),
                                style: const TextStyle(
                                    color: Colors.white70, fontSize: 12)),
                          ],
                        ),
                      ),
                    ],
                  );
                },
              );
            },
          ),
        ],
      ),
    );
  }
}
