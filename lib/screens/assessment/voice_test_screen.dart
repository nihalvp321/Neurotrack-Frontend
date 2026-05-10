import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:audioplayers/audioplayers.dart';
import 'package:record/record.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:file_picker/file_picker.dart';
import '../../services/api_service.dart';
import '../../models/assessment_state.dart';
import '../../theme/app_colors.dart';
import 'spiral_test_screen.dart';

enum VoiceTestState { instructions, countdown, recording, processing, complete }

class VoiceTestScreen extends StatefulWidget {
  final AssessmentState assessmentState;
  const VoiceTestScreen({super.key, required this.assessmentState});

  @override
  State<VoiceTestScreen> createState() => _VoiceTestScreenState();
}

class _VoiceTestScreenState extends State<VoiceTestScreen> {
  VoiceTestState _testState = VoiceTestState.instructions;
  final AudioRecorder _recorder = AudioRecorder();
  final AudioPlayer _audioPlayer = AudioPlayer();
  double _recordingProgress = 0.0;
  Timer? _timer;
  Timer? _waveformTimer;
  List<double> _waveformHeights = List.generate(10, (_) => 5.0);
  int _countdownSeconds = 3;

  String _jitterVal = "---";
  String _shimmerVal = "---";
  String _hnrVal = "---";

  @override
  void dispose() {
    _recorder.dispose();
    _audioPlayer.dispose();
    _timer?.cancel();
    _waveformTimer?.cancel();
    super.dispose();
  }

  void _startCountdown() {
    setState(() {
      _testState = VoiceTestState.countdown;
      _countdownSeconds = 3;
    });

    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() {
        if (_countdownSeconds > 1) {
          _countdownSeconds--;
        } else {
          _timer?.cancel();
          _startRecording();
        }
      });
    });
  }

  Future<void> _startRecording() async {
    if (await _recorder.hasPermission()) {
      final directory = await getTemporaryDirectory();
      // Use .wav for LibROSA compatibility
      final path = '${directory.path}/voice_test.wav';

      const config = RecordConfig(
        encoder: AudioEncoder.wav,
        sampleRate: 44100,
        bitRate: 128000,
      );
      await _recorder.start(config, path: path);

      setState(() {
        _testState = VoiceTestState.recording;
        _recordingProgress = 0.0;
      });

      _startWaveformAnimation();

      _timer = Timer.periodic(const Duration(milliseconds: 50), (timer) {
        setState(() {
          _recordingProgress += 0.01; // Approx 5 seconds
          if (_recordingProgress >= 1.0) {
            _timer?.cancel();
            _stopRecording();
          }
        });
      });
    }
  }

  void _startWaveformAnimation() {
    _waveformTimer = Timer.periodic(const Duration(milliseconds: 100), (timer) {
      setState(() {
        _waveformHeights = List.generate(
          10,
          (_) => 5.0 + Random().nextDouble() * 30.0,
        );
      });
    });
  }

  Future<void> _stopRecording() async {
    final path = await _recorder.stop();
    _waveformTimer?.cancel();

    if (path == null) return;
    _processAudioFile(path);
  }

  Future<void> _pickAndUploadFile() async {
    FilePickerResult? result = await FilePicker.pickFiles(type: FileType.audio);

    if (result != null && result.files.single.path != null) {
      _processAudioFile(result.files.single.path!);
    }
  }

  Future<void> _processAudioFile(String path) async {
    setState(() {
      _testState = VoiceTestState.processing;
    });

    try {
      final prefs = await SharedPreferences.getInstance();
      final email = prefs.getString('user_email') ?? "anonymous";

      final result = await ApiService.predictVoice(email, path);

      if (result != null && result.containsKey('score') && mounted) {
        setState(() {
          widget.assessmentState.voiceScore = result['score'];
          widget.assessmentState.voiceFeatures = List<double>.from(result['features']);
          final List<dynamic> features = result['features'];
          _jitterVal = "${features[3].toStringAsFixed(3)}%";
          _shimmerVal = "${features[8].toStringAsFixed(3)}%";
          _hnrVal = "${features[15].toStringAsFixed(1)} dB";
          _testState = VoiceTestState.complete;
        });

        // Sound & Vibration
        _audioPlayer.setVolume(1.0);
        _audioPlayer.play(AssetSource('sounds/finish.mp3')).catchError((e) {
          print("[Audio Error] Voice: $e");
        });
        for (int i = 0; i < 5; i++) {
          Future.delayed(Duration(milliseconds: i * 200), () => HapticFeedback.vibrate());
        }

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'TEST COMPLETE',
                textAlign: TextAlign.center,
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              backgroundColor: Colors.green,
              duration: Duration(seconds: 2),
            ),
          );
        }
      } else {
        setState(() {
          _testState = VoiceTestState.instructions;
        });
        if (mounted) {
          final errorMessage = result?['detail'] ?? 'Processing failed. Please try again.';
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(errorMessage),
              backgroundColor: Colors.redAccent,
            ),
          );
        }
      }
    } catch (e) {
      print("Error during voice processing: $e");
      setState(() {
        _testState = VoiceTestState.instructions;
      });
    }

    // Auto-navigation removed to allow manual review and restart
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text('Voice Test'),
        backgroundColor: Colors.white,
        foregroundColor: AppColors.deepViolet,
        elevation: 0,
        automaticallyImplyLeading: false,
      ),
      body: Column(
        children: [
          LinearProgressIndicator(
            value: 0.25, // 1/4
            backgroundColor: AppColors.softLavender,
            valueColor: AlwaysStoppedAnimation<Color>(AppColors.vibrantPink),
          ),
          Expanded(child: _buildStateContent()),
        ],
      ),
    );
  }

  Widget _buildStateContent() {
    switch (_testState) {
      case VoiceTestState.instructions:
        return _buildInstructions();
      case VoiceTestState.countdown:
        return _buildCountdown();
      case VoiceTestState.recording:
        return _buildRecording();
      case VoiceTestState.processing:
        return _buildProcessing();
      case VoiceTestState.complete:
        return _buildComplete();
    }
  }

  Widget _buildInstructions() {
    return Padding(
      padding: const EdgeInsets.all(30.0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.mic_none_rounded, size: 80, color: AppColors.indigo),
          const SizedBox(height: 30),
          const Text(
            'How to perform the test:',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: AppColors.deepViolet,
            ),
          ),
          const SizedBox(height: 15),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.softLavender.withOpacity(0.3),
              borderRadius: BorderRadius.circular(15),
              border: Border.all(color: AppColors.indigo.withOpacity(0.1)),
            ),
            child: const Column(
              children: [
                _InstructionStep(
                  icon: Icons.settings_voice,
                  text: 'Take a deep breath',
                ),
                SizedBox(height: 12),
                _InstructionStep(
                  icon: Icons.record_voice_over,
                  text: 'Say "AAAAAAAH" steadily',
                ),
                SizedBox(height: 12),
                _InstructionStep(
                  icon: Icons.timer_outlined,
                  text: 'Keep it constant for 5 seconds',
                ),
                SizedBox(height: 12),
                _InstructionStep(
                  icon: Icons.phone_android,
                  text: 'Hold phone 20cm from mouth',
                ),
              ],
            ),
          ),
          const SizedBox(height: 40),
          SizedBox(
            width: double.infinity,
            height: 55,
            child: ElevatedButton.icon(
              onPressed: _startCountdown,
              icon: const Icon(Icons.play_arrow_rounded, color: Colors.white),
              label: const Text(
                'Start Recording',
                style: TextStyle(fontSize: 18, color: Colors.white),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.deepViolet,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(15),
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'OR',
            style: TextStyle(color: Colors.grey, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            height: 55,
            child: OutlinedButton.icon(
              onPressed: _pickAndUploadFile,
              icon: const Icon(
                Icons.upload_file_rounded,
                color: AppColors.deepViolet,
              ),
              label: const Text(
                'Upload Audio File',
                style: TextStyle(fontSize: 18, color: AppColors.deepViolet),
              ),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: AppColors.deepViolet, width: 2),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(15),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProcessing() {
    return const Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircularProgressIndicator(color: AppColors.vibrantPink),
          SizedBox(height: 20),
          Text(
            'Analyzing your voice...',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: AppColors.deepViolet,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCountdown() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text(
            'Get Ready',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: AppColors.deepViolet,
            ),
          ),
          const SizedBox(height: 30),
          Text(
            '$_countdownSeconds',
            style: const TextStyle(
              fontSize: 100,
              fontWeight: FontWeight.bold,
              color: AppColors.vibrantPink,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecording() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(
            width: 150,
            height: 150,
            child: CircularProgressIndicator(
              value: _recordingProgress,
              strokeWidth: 10,
              backgroundColor: AppColors.softLavender,
              valueColor: const AlwaysStoppedAnimation<Color>(
                AppColors.vibrantPink,
              ),
            ),
          ),
          const SizedBox(height: 50),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: _waveformHeights.map((h) {
              return Container(
                margin: const EdgeInsets.symmetric(horizontal: 2),
                width: 4,
                height: h,
                decoration: BoxDecoration(
                  color: AppColors.deepViolet,
                  borderRadius: BorderRadius.circular(2),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildComplete() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.check_circle, color: Colors.green, size: 80),
          const SizedBox(height: 20),
          const Text(
            'Voice Test Complete',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 30),
          _buildResultCard('Jitter', _jitterVal),
          _buildResultCard('Shimmer', _shimmerVal),
          _buildResultCard('HNR', _hnrVal),
          const SizedBox(height: 40),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 40),
            child: Column(
              children: [
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) =>
                              SpiralTestScreen(assessmentState: widget.assessmentState),
                        ),
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.deepViolet,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                    ),
                    child: const Text('Continue to Next Test', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                  ),
                ),
                const SizedBox(height: 15),
                TextButton.icon(
                  onPressed: () {
                    setState(() {
                      _testState = VoiceTestState.instructions;
                    });
                  },
                  icon: const Icon(Icons.refresh_rounded, color: AppColors.vibrantPink),
                  label: const Text('Retake Voice Test', style: TextStyle(color: AppColors.vibrantPink, fontWeight: FontWeight.w600)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildResultCard(String label, String value) {
    return Container(
      width: 250,
      margin: const EdgeInsets.only(bottom: 15),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: AppColors.softLavender.withOpacity(0.3),
        borderRadius: BorderRadius.circular(15),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
          Text(
            value,
            style: const TextStyle(
              color: AppColors.deepViolet,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

class _InstructionStep extends StatelessWidget {
  final IconData icon;
  final String text;

  const _InstructionStep({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 24, color: AppColors.vibrantPink),
        const SizedBox(width: 15),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w500,
              color: AppColors.indigo,
            ),
          ),
        ),
      ],
    );
  }
}
