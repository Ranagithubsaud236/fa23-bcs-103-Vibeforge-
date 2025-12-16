// lib/screens/effects_screen.dart
import 'dart:io';
import 'dart:ui';

import 'package:ffmpeg_kit_flutter_new/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new/ffmpeg_session.dart';
import 'package:ffmpeg_kit_flutter_new/return_code.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';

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

class EffectsScreen extends StatefulWidget {
  final String? initialFilePath;

  const EffectsScreen({super.key, this.initialFilePath});

  @override
  State<EffectsScreen> createState() => _EffectsScreenState();
}

class _EffectsScreenState extends State<EffectsScreen> {
  String? _selectedAudioPath;
  double _speedValue = 1.0;
  String _selectedReverbEffect = 'None';
  String _message = 'Select an audio file to apply effects.';
  bool _isProcessing = false;
  String? _lastSavedFilePath;
  String? _currentPreviewTempFilePath;

  late AudioPlayer _audioPlayer;
  bool _isShowingPreview = false;
  final TextEditingController _outputFileNameController =
      TextEditingController();

  // UPDATED EFFECTS WITH WORKING 8D AND BASS BOOST
  final List<Map<String, dynamic>> _reverbEffectsData = [
    {
      'name': 'None',
      'icon': Icons.volume_off,
      'color': Colors.grey,
      'filter': ''
    },
    {
      'name': 'Small Room',
      'icon': Icons.chair,
      'color': Colors.blueGrey,
      'filter': 'aecho=0.8:0.9:500:0.2'
    },
    {
      'name': 'Medium Hall',
      'icon': Icons.museum,
      'color': Colors.indigo,
      'filter': 'aecho=0.8:0.9:1000:0.3'
    },
    {
      'name': 'Large Cathedral',
      'icon': Icons.church,
      'color': Colors.deepPurple,
      'filter': 'aecho=0.8:0.9:1500:0.4'
    },
    {
      'name': 'Echo',
      'icon': Icons.eco,
      'color': Colors.teal,
      'filter': 'aecho=0.8:0.9:100:0.4'
    },
    {
      'name': '8D Audio',
      'icon': Icons.surround_sound,
      'color': Colors.orange,
      // UPDATED 8D EFFECT THAT WORKS RELIABLY
      'filter': 'apulsator=hz=0.125'
    },
    {
      'name': '3D Ambiance',
      'icon': Icons.threed_rotation,
      'color': Colors.deepOrange,
      'filter': 'aecho=0.8:0.9:200:0.3,aecho=0.8:0.9:400:0.2'
    },
    {
      'name': 'Bass Boost',
      'icon': Icons.graphic_eq,
      'color': Colors.pink,
      // REPLACED VIBRATO WITH BASS BOOST USING EQUALIZER
      'filter': 'equalizer=f=100:width_type=h:width=100:g=8'
    },
  ];

  @override
  void initState() {
    super.initState();
    _audioPlayer = AudioPlayer();
    if (widget.initialFilePath != null) {
      _selectedAudioPath = widget.initialFilePath;
      _message =
          'File from converter ready: ${widget.initialFilePath!.split('/').last}';
      _outputFileNameController.text = _selectedAudioPath!
          .split('/')
          .last
          .replaceAll(RegExp(r'\.[^.]*$'), '');
    }
    _audioPlayer.playerStateStream.listen((playerState) {
      if (playerState.playing ||
          playerState.processingState == ProcessingState.loading ||
          playerState.processingState == ProcessingState.buffering) {
        if (!_isShowingPreview) {
          setState(() {
            _isShowingPreview = true;
          });
        }
      } else {
        if (_isShowingPreview &&
            playerState.processingState != ProcessingState.loading &&
            playerState.processingState != ProcessingState.buffering) {
          setState(() {
            _isShowingPreview = false;
          });
        }
      }
    });
  }

  @override
  void dispose() {
    _audioPlayer.dispose();
    _outputFileNameController.dispose();
    _deleteTempFile(_currentPreviewTempFilePath);
    super.dispose();
  }

  Future<void> _pickAudio() async {
    await _audioPlayer.stop();
    setState(() {
      _isShowingPreview = false;
      _outputFileNameController.clear();
    });

    var storageStatus = await Permission.storage.request();
    if (!storageStatus.isGranted) {
      setState(() {
        _message =
            'Storage permission denied. Please grant permission in settings.';
      });
      openAppSettings();
      return;
    }

    setState(() {
      _isProcessing = true;
      _message = 'Opening file picker...';
    });

    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.audio,
        allowMultiple: false,
      );

      setState(() {
        _isProcessing = false;
      });

      if (result != null && result.files.single.path != null) {
        setState(() {
          _selectedAudioPath = result.files.single.path!;
          _message = 'Audio selected: ${result.files.single.name}';
          _lastSavedFilePath = null;
          _outputFileNameController.text =
              result.files.single.name!.replaceAll(RegExp(r'\.[^.]*$'), '');
          _stopAndResetPreview();
        });
      } else {
        setState(() {
          _message = 'Audio selection cancelled.';
        });
      }
    } catch (e) {
      setState(() {
        _message = 'Error picking audio: $e';
      });
    } finally {
      setState(() {
        _isProcessing = false;
      });
    }
  }

  Future<void> _applyAndSaveEffects() async {
    if (_selectedAudioPath == null) return;

    String outputBaseName = _outputFileNameController.text.trim();
    if (outputBaseName.isEmpty) return;

    await _audioPlayer.stop();
    setState(() {
      _isShowingPreview = false;
    });

    setState(() {
      _isProcessing = true;
      _message = 'Applying effects and saving...';
    });

    final baseExternalDir = await getExternalStorageDirectory();
    if (baseExternalDir == null) {
      setState(() {
        _isProcessing = false;
      });
      return;
    }

    final String packageName = (await PackageInfo.fromPlatform()).packageName;
    final rootStorage = baseExternalDir.path.split('/Android').first;
    final mediaPath = '$rootStorage/Android/media/$packageName';
    final vibeForgeMediaDir = Directory('$mediaPath/VibeForge');

    if (!await vibeForgeMediaDir.exists()) {
      try {
        await vibeForgeMediaDir.create(recursive: true);
      } catch (e) {
        setState(() {
          _isProcessing = false;
        });
        return;
      }
    }

    String newFileName = outputBaseName;

    List<String> ffmpegFilters = [];
    if (_speedValue != 1.0) {
      ffmpegFilters.add('atempo=$_speedValue');
    }

    final selectedEffectData = _reverbEffectsData.firstWhere(
        (effect) => effect['name'] == _selectedReverbEffect,
        orElse: () => {'filter': ''});
    final reverbFilter = selectedEffectData['filter'] as String;
    if (reverbFilter.isNotEmpty) {
      ffmpegFilters.add(reverbFilter);
    }

    // SAFELY HANDLE FILTER CHAIN
    String filterGraph = ffmpegFilters.join(',');
    if (filterGraph.isEmpty) {
      filterGraph = 'anull'; // Null filter when no effects
    }

    if (!newFileName.toLowerCase().endsWith('.mp3')) {
      newFileName += '.mp3';
    }

    final savePath = '${vibeForgeMediaDir.path}/$newFileName';

    List<String> command = [
      '-i',
      _selectedAudioPath!,
      '-vn',
    ];

    // Always apply filter graph (even if it's null filter)
    command.addAll(['-af', filterGraph]);
    command.add(savePath);

    try {
      final FFmpegSession session =
          await FFmpegKit.executeWithArguments(command);
      final ReturnCode? returnCode = await session.getReturnCode();

      if (ReturnCode.isSuccess(returnCode)) {
        setState(() {
          _lastSavedFilePath = savePath;
          _message = 'Effects applied and saved! Output: $newFileName';
        });
      } else if (ReturnCode.isCancel(returnCode)) {
        setState(() {
          _message = 'Audio processing cancelled.';
        });
      } else {
        final error = await session.getFailStackTrace();
        final errorMessage =
            error != null && error.isNotEmpty ? error : 'Unknown FFmpeg error.';
        setState(() {
          _message = 'Error applying effects. Error: $errorMessage';
        });
      }
    } catch (e) {
      setState(() {
        _message = 'Unexpected error: $e';
      });
    } finally {
      setState(() {
        _isProcessing = false;
      });
    }
  }

  Future<void> _previewFile() async {
    if (_selectedAudioPath == null) return;

    await _audioPlayer.stop();
    setState(() {
      _isShowingPreview = false;
      _message = 'Generating preview...';
      _isProcessing = true;
    });

    if (_currentPreviewTempFilePath != null) {
      await _deleteTempFile(_currentPreviewTempFilePath!);
      _currentPreviewTempFilePath = null;
    }

    final tempDir = await getTemporaryDirectory();
    final tempFileName =
        'vibe_forge_preview_${DateTime.now().millisecondsSinceEpoch}.mp3';
    final tempFilePath = '${tempDir.path}/$tempFileName';

    List<String> ffmpegFilters = [];
    if (_speedValue != 1.0) {
      ffmpegFilters.add('atempo=$_speedValue');
    }

    final selectedEffectData = _reverbEffectsData.firstWhere(
        (effect) => effect['name'] == _selectedReverbEffect,
        orElse: () => {'filter': ''});
    final reverbFilter = selectedEffectData['filter'] as String;
    if (reverbFilter.isNotEmpty) {
      ffmpegFilters.add(reverbFilter);
    }

    // SAFELY HANDLE FILTER CHAIN
    String filterGraph = ffmpegFilters.join(',');
    if (filterGraph.isEmpty) {
      filterGraph = 'anull'; // Null filter when no effects
    }

    List<String> command = [
      '-i', _selectedAudioPath!,
      '-ss', '0',
      '-t', '15',
      '-vn',
      '-af', filterGraph, // Always apply filter graph
      tempFilePath,
    ];

    try {
      final FFmpegSession session =
          await FFmpegKit.executeWithArguments(command);
      final ReturnCode? returnCode = await session.getReturnCode();

      if (ReturnCode.isSuccess(returnCode)) {
        await _audioPlayer.setFilePath(tempFilePath);
        await _audioPlayer.play();
        setState(() {
          _isShowingPreview = true;
          _message = 'Playing preview with current effects.';
        });
        _currentPreviewTempFilePath = tempFilePath;
      } else {
        final error = await session.getFailStackTrace();
        final errorMessage =
            error != null && error.isNotEmpty ? error : 'Unknown FFmpeg error.';
        setState(() {
          _isShowingPreview = false;
          _message = 'Error generating preview. Error: $errorMessage';
        });
      }
    } catch (e) {
      setState(() {
        _isShowingPreview = false;
        _message = 'Error during preview: $e';
      });
    } finally {
      setState(() {
        _isProcessing = false;
      });
    }
  }

  Future<void> _deleteTempFile(String? filePath) async {
    if (filePath == null) return;
    try {
      final file = File(filePath);
      if (await file.exists()) {
        await file.delete();
      }
    } catch (e) {
      print('Error deleting temporary file $filePath: $e');
    }
  }

  Future<void> _stopAndResetPreview() async {
    if (_audioPlayer.playerState.playing ||
        _audioPlayer.playerState.processingState == ProcessingState.loading ||
        _audioPlayer.playerState.processingState == ProcessingState.buffering) {
      await _audioPlayer.stop();
    }
    setState(() {
      _isShowingPreview = false;
      _message = 'Effects changed. Tap "Play Preview" to hear changes.';
    });

    if (_currentPreviewTempFilePath != null) {
      await _deleteTempFile(_currentPreviewTempFilePath!);
      _currentPreviewTempFilePath = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Color(0xFF1A1A2E),
            Color(0xFF2C0B52),
            Color(0xFF4A00E0),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const SizedBox(height: 30), // Space after custom app bar

            const Text(
              'Audio Effects',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white,
                fontSize: 26,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: 30),
            GestureDetector(
              onTap: _isProcessing ? null : _pickAudio,
              child: DottedBorderContainer(
                borderColor: Colors.white70,
                strokeWidth: 2,
                dashPattern: const [6, 3],
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.05),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.audiotrack,
                          size: 80, color: Colors.purpleAccent),
                      const SizedBox(height: 10),
                      Text(
                        _selectedAudioPath != null
                            ? 'Selected: ${_selectedAudioPath!.split('/').last}'
                            : 'Select any audio file',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 18,
                          color: _selectedAudioPath != null
                              ? Colors.white
                              : Colors.white70,
                          fontWeight: _selectedAudioPath != null
                              ? FontWeight.bold
                              : FontWeight.normal,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 25),
            if (_selectedAudioPath != null) ...[
              const SizedBox(height: 40),
              _buildSectionTitle('Rename Output File'),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20.0),
                child: TextField(
                  controller: _outputFileNameController,
                  enabled: !_isProcessing,
                  style: const TextStyle(color: Colors.white, fontSize: 18),
                  decoration: InputDecoration(
                    hintText: 'Enter new file name (e.g., MyAwesomeTrack)',
                    hintStyle: TextStyle(color: Colors.white.withOpacity(0.5)),
                    filled: true,
                    fillColor: Colors.white.withOpacity(0.1),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(15),
                      borderSide: BorderSide.none,
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(15),
                      borderSide: const BorderSide(
                          color: Colors.purpleAccent, width: 2),
                    ),
                    prefixIcon: const Icon(Icons.drive_file_rename_outline,
                        color: Colors.purpleAccent),
                  ),
                ),
              ),
              const SizedBox(height: 40),
              _buildSectionTitle('Adjust Speed'),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(25),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.3),
                      blurRadius: 15,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    Text(
                      '${_speedValue.toStringAsFixed(2)}x',
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 48,
                          fontWeight: FontWeight.bold,
                          fontFeatures: [FontFeature.tabularFigures()]),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.remove_circle,
                              color: Colors.blueAccent, size: 36),
                          onPressed: _isProcessing
                              ? null
                              : () {
                                  setState(() {
                                    _speedValue =
                                        (_speedValue - 0.05).clamp(0.5, 1.5);
                                    _stopAndResetPreview();
                                  });
                                },
                        ),
                        Expanded(
                          child: SliderTheme(
                            data: SliderTheme.of(context).copyWith(
                              activeTrackColor: Colors.lightBlueAccent,
                              inactiveTrackColor:
                                  Colors.lightBlueAccent.withOpacity(0.3),
                              thumbColor: Colors.cyanAccent,
                              overlayColor:
                                  Colors.lightBlueAccent.withOpacity(0.2),
                              thumbShape: const RoundSliderThumbShape(
                                  enabledThumbRadius: 12.0),
                              overlayShape: const RoundSliderOverlayShape(
                                  overlayRadius: 24.0),
                              trackHeight: 8.0,
                            ),
                            child: Slider(
                              value: _speedValue,
                              min: 0.5,
                              max: 1.5,
                              divisions: 20,
                              label: _speedValue.toStringAsFixed(2),
                              onChanged: _isProcessing
                                  ? null
                                  : (double value) {
                                      setState(() {
                                        _speedValue = value;
                                        _stopAndResetPreview();
                                      });
                                    },
                            ),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.add_circle,
                              color: Colors.blueAccent, size: 36),
                          onPressed: _isProcessing
                              ? null
                              : () {
                                  setState(() {
                                    _speedValue =
                                        (_speedValue + 0.05).clamp(0.5, 1.5);
                                    _stopAndResetPreview();
                                  });
                                },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 40),
              _buildSectionTitle('Select Reverb Effect'),
              Wrap(
                spacing: 15.0,
                runSpacing: 15.0,
                alignment: WrapAlignment.center,
                children: _reverbEffectsData.map((effect) {
                  bool isSelected = _selectedReverbEffect == effect['name'];
                  Color cardColor = effect['color'];
                  return GestureDetector(
                    onTap: _isProcessing
                        ? null
                        : () {
                            setState(() {
                              _selectedReverbEffect = effect['name'];
                              _stopAndResetPreview();
                            });
                          },
                    child: Container(
                      width: MediaQuery.of(context).size.width / 2.5,
                      padding: const EdgeInsets.all(15),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? cardColor.withOpacity(0.6)
                            : cardColor.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(15),
                        border: Border.all(
                          color: isSelected
                              ? cardColor
                              : cardColor.withOpacity(0.5),
                          width: isSelected ? 3.0 : 1.0,
                        ),
                        boxShadow: isSelected
                            ? [
                                BoxShadow(
                                  color: cardColor.withOpacity(0.4),
                                  blurRadius: 12,
                                  spreadRadius: 3,
                                ),
                              ]
                            : [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.2),
                                  blurRadius: 5,
                                  spreadRadius: 1,
                                )
                              ],
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            effect['icon'],
                            size: 40,
                            color: isSelected ? Colors.white : Colors.white70,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            effect['name'],
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: isSelected ? Colors.white : Colors.white70,
                              fontWeight: isSelected
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                              fontSize: 16,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 40),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _isProcessing ? null : _previewFile,
                      icon: _audioPlayer.playerState.playing
                          ? const Icon(Icons.pause_circle_filled,
                              color: Colors.white, size: 30)
                          : const Icon(Icons.play_circle_fill,
                              color: Colors.white, size: 30),
                      label: Text(
                          _audioPlayer.playerState.playing
                              ? 'Pause Preview'
                              : 'Play Preview',
                          style: const TextStyle(fontSize: 18)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.blueAccent,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 15),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(25)),
                        elevation: 5,
                      ),
                    ),
                  ),
                  const SizedBox(width: 15),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _isProcessing ? null : _applyAndSaveEffects,
                      icon:
                          const Icon(Icons.save, color: Colors.white, size: 30),
                      label: const Text('Save Modified',
                          style: TextStyle(fontSize: 18)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 15),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(25)),
                        elevation: 5,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 30),
              Visibility(
                visible: _isShowingPreview,
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  margin: const EdgeInsets.only(top: 20),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.3),
                    borderRadius: BorderRadius.circular(15),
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
                          final playing = playerState?.playing ?? false;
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
                                    playing
                                        ? Icons.pause_circle_filled
                                        : Icons.play_circle_filled,
                                    color: Colors.white,
                                    size: 50,
                                  ),
                                  onPressed: _previewFile,
                                ),
                                IconButton(
                                  icon: Icon(
                                    Icons.stop_circle,
                                    color: Colors.redAccent,
                                    size: 50,
                                  ),
                                  onPressed: () {
                                    _audioPlayer.stop();
                                    setState(() {
                                      _isShowingPreview = false;
                                    });
                                  },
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
                                      inactiveTrackColor: Colors.white38,
                                      thumbColor: Colors.white,
                                      overlayColor:
                                          Colors.purpleAccent.withOpacity(0.2),
                                      thumbShape: const RoundSliderThumbShape(
                                          enabledThumbRadius: 8.0),
                                      overlayShape:
                                          const RoundSliderOverlayShape(
                                              overlayRadius: 16.0),
                                    ),
                                    child: Slider(
                                      min: 0.0,
                                      max: duration.inMilliseconds.toDouble(),
                                      value: position.inMilliseconds.toDouble(),
                                      onChanged: (value) {
                                        _audioPlayer.seek(Duration(
                                            milliseconds: value.toInt()));
                                      },
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8.0),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          _formatDuration(position),
                                          style: const TextStyle(
                                              color: Colors.white70),
                                        ),
                                        Text(
                                          _formatDuration(duration),
                                          style: const TextStyle(
                                              color: Colors.white70),
                                        ),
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
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _formatDuration(Duration duration) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    final minutes = twoDigits(duration.inMinutes.remainder(60));
    final seconds = twoDigits(duration.inSeconds.remainder(60));
    return '$minutes:$seconds';
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 15.0),
      child: Text(
        title,
        style: const TextStyle(
            color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
        textAlign: TextAlign.center,
      ),
    );
  }
}
