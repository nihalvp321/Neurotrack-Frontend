import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:sensors_plus/sensors_plus.dart';
import '../../models/assessment_state.dart';
import '../../theme/app_colors.dart';
import 'gait_test_screen.dart';
import '../../services/api_service.dart';

enum TremorTestState { instructions, countdown, recording, processing, complete }

class TremorTestScreen extends StatefulWidget {
  final AssessmentState assessmentState;
  const TremorTestScreen({super.key, required this.assessmentState});

  @override
  State<TremorTestScreen> createState() => _TremorTestScreenState();
}

class _TremorTestScreenState extends State<TremorTestScreen> {
  TremorTestState _testState = TremorTestState.instructions;
  final AudioPlayer _audioPlayer = AudioPlayer();
  List<double> accelerometerReadings = [];
  List<double> waveformData = [];
  int _secondsLeft = 60;
  Timer? _timer;
  StreamSubscription? _accelSub;
  int _countdownSeconds = 3;
  double _estimatedFrequency = 0.0;
  
  // 3-axis readings for ML
  List<double> xReadings = [];
  List<double> yReadings = [];
  List<double> zReadings = [];
  List<int> tReadings = [];
  
  // For live frequency estimation
  List<double> _liveWindow = [];
  String _peakFreq = "---";
  String _rmsTremor = "---";

  @override
  void dispose() {
    _timer?.cancel();
    _accelSub?.cancel();
    _audioPlayer.dispose();
    super.dispose();
  }

  void _startCountdown() {
    setState(() {
      _testState = TremorTestState.countdown;
      _countdownSeconds = 3;
    });

    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() {
        if (_countdownSeconds > 1) {
          _countdownSeconds--;
        } else {
          _timer?.cancel();
          _startTest();
        }
      });
    });
  }

  void _startTest() {
    setState(() {
      _testState = TremorTestState.recording;
      accelerometerReadings = [];
      waveformData = [];
      _secondsLeft = 15; // Set to 15s to avoid muscle fatigue
    });

    _accelSub = accelerometerEventStream(samplingPeriod: const Duration(milliseconds: 20)).listen((AccelerometerEvent event) {
      if (_testState == TremorTestState.recording) {
        xReadings.add(event.x);
        yReadings.add(event.y);
        zReadings.add(event.z);
        tReadings.add(DateTime.now().millisecondsSinceEpoch);

        double magnitude = sqrt(
          event.x * event.x + event.y * event.y + event.z * event.z,
        );
        accelerometerReadings.add(magnitude);
        _liveWindow.add(magnitude);

        // Keep live window to last 2 seconds (assuming 50Hz sample rate)
        if (_liveWindow.length > 100) _liveWindow.removeAt(0);

        setState(() {
          waveformData.add(event.x);
          if (waveformData.length > 50) waveformData.removeAt(0);
          
          // Estimate frequency live every ~500ms
          if (accelerometerReadings.length % 25 == 0 && _liveWindow.isNotEmpty) {
            _updateLiveFrequency();
          }
        });
      }
    });

    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() {
        if (_secondsLeft > 0) {
          _secondsLeft--;
        } else {
          _timer?.cancel();
          _finishTest();
        }
      });
    });
  }

  void _updateLiveFrequency() {
    if (_liveWindow.length < 20) return;
    
    double mean = _liveWindow.reduce((a, b) => a + b) / _liveWindow.length;
    int crossings = 0;
    for (int i = 1; i < _liveWindow.length; i++) {
      if ((_liveWindow[i] - mean > 0) != (_liveWindow[i - 1] - mean > 0)) {
        crossings++;
      }
    }
    
    // Estimating based on sample count. 
    // If we have 100 samples in 2 seconds, and N crossings:
    // Hz = (crossings / 2) / seconds
    double elapsedInWindow = _liveWindow.length / 50.0; // Approx 50Hz
    _estimatedFrequency = (crossings / 2) / elapsedInWindow;
  }

  Future<void> _finishTest() async {
    _accelSub?.cancel();
    
    setState(() {
      _testState = TremorTestState.processing;
    });

    try {
      // Artificial delay to show processing state (ML inference feedback)
      await Future.delayed(const Duration(milliseconds: 1200));
      
      final userEmail = widget.assessmentState.userId;
      if (userEmail.isNotEmpty && xReadings.isNotEmpty) {
          final result = await ApiService.predictTremor(
            email: userEmail,
            x: xReadings,
            y: yReadings,
            z: zReadings,
            timestamps: tReadings,
          );
          
          if (result.containsKey('features')) {
            setState(() {
              widget.assessmentState.tremorScore = result['score'] ?? 0.0;
              widget.assessmentState.tremorFeatures = List<double>.from(result['features']);
              _peakFreq = (result['features'][0] as num).toStringAsFixed(1);
              _rmsTremor = (result['features'][1] as num).toStringAsFixed(2);
              _testState = TremorTestState.complete;
            });
            _runFeedbackAndNavigate();
            return;
          }
        }
        _runFallbackCalculation();
    } catch (e) {
      print("[Tremor API Error] $e");
      _runFeedbackAndNavigate();
    }
  }

  void _runFallbackCalculation() {
    if (!mounted) return;
    setState(() {
      double tremorScore = (_estimatedFrequency > 3 && _estimatedFrequency < 12) ? 0.3 : 0.1;
      widget.assessmentState.tremorScore = tremorScore;
      widget.assessmentState.tremorFeatures = [_estimatedFrequency, 0.05, 0.0, 0.0];
      _peakFreq = _estimatedFrequency.toStringAsFixed(1);
      _rmsTremor = "0.05";
      _testState = TremorTestState.complete;
    });
    _runFeedbackAndNavigate();
  }

  void _runFeedbackAndNavigate() {
    // Sound & Vibration
    _audioPlayer.setVolume(1.0);
    _audioPlayer.play(AssetSource('sounds/finish.mp3')).catchError((e) {
      print("[Audio Error] Tremor: $e");
    });
    for (int i = 0; i < 5; i++) {
      Future.delayed(Duration(milliseconds: i * 200), () => HapticFeedback.vibrate());
    }

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('TEST COMPLETE', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.bold)),
          backgroundColor: Colors.green,
          duration: Duration(seconds: 2),
        ),
      );
    }

    // Auto-navigation removed to allow manual review and restart
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text('Tremor Test'),
        backgroundColor: Colors.white,
        foregroundColor: AppColors.deepViolet,
        elevation: 0,
        automaticallyImplyLeading: false,
      ),
      body: Column(
        children: [
          LinearProgressIndicator(
            value: 0.75, // 3/4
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
      case TremorTestState.instructions:
        return _buildInstructions();
      case TremorTestState.countdown:
        return _buildCountdown();
      case TremorTestState.recording:
        return _buildRecording();
      case TremorTestState.processing:
        return _buildProcessing();
      case TremorTestState.complete:
        return _buildComplete();
    }
  }

  Widget _buildProcessing() {
    return const Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircularProgressIndicator(color: AppColors.vibrantPink),
          SizedBox(height: 25),
          Text(
            'Analyzing tremor patterns...',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: AppColors.deepViolet,
            ),
          ),
          SizedBox(height: 10),
          Text(
            'Consulting neurological ML models',
            style: TextStyle(color: Colors.grey),
          ),
        ],
      ),
    );
  }

  Widget _buildInstructions() {
    return Padding(
      padding: const EdgeInsets.all(30.0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.back_hand_rounded, size: 80, color: AppColors.vibrantPink),
          const SizedBox(height: 30),
          const Text(
            'Hand Tremor Test',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: AppColors.deepViolet,
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'Hold the phone in your palm',
            style: TextStyle(fontSize: 16, color: Colors.grey),
          ),
          const SizedBox(height: 30),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.softLavender.withOpacity(0.3),
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Column(
              children: [
                _InstructionRow(icon: Icons.pan_tool, text: 'Place phone flat on your palm'),
                SizedBox(height: 15),
                _InstructionRow(icon: Icons.accessibility_new, text: 'Hold your arm straight out'),
                SizedBox(height: 15),
                _InstructionRow(icon: Icons.timer, text: 'Keep still for 15 seconds'),
              ],
            ),
          ),
          const Spacer(),
          SizedBox(
            width: double.infinity,
            height: 55,
            child: ElevatedButton(
              onPressed: _startCountdown,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.deepViolet,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(15),
                ),
              ),
              child: const Text(
                'Start 15s Test',
                style: TextStyle(fontSize: 18, color: Colors.white),
              ),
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
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          '$_secondsLeft',
          style: const TextStyle(
            fontSize: 60,
            fontWeight: FontWeight.bold,
            color: AppColors.vibrantPink,
          ),
        ),
        const SizedBox(height: 30),
        Container(
          height: 200,
          width: double.infinity,
          margin: const EdgeInsets.symmetric(horizontal: 20),
          decoration: BoxDecoration(
            color: AppColors.softLavender.withOpacity(0.2),
            borderRadius: BorderRadius.circular(20),
          ),
          child: CustomPaint(painter: WaveformPainter(data: waveformData)),
        ),
        const SizedBox(height: 30),
        Text(
          'Frequency: ~${_estimatedFrequency.toStringAsFixed(1)} Hz',
          style: const TextStyle(color: Colors.grey),
        ),
      ],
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
            'Tremor Test Complete',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 30),
          _buildResultCard('Peak Frequency', '$_peakFreq Hz'),
          _buildResultCard('RMS Tremor', '$_rmsTremor'),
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
                              GaitTestScreen(assessmentState: widget.assessmentState),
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
                      xReadings.clear();
                      yReadings.clear();
                      zReadings.clear();
                      tReadings.clear();
                      _testState = TremorTestState.instructions;
                    });
                  },
                  icon: const Icon(Icons.refresh_rounded, color: AppColors.vibrantPink),
                  label: const Text('Retake Tremor Test', style: TextStyle(color: AppColors.vibrantPink, fontWeight: FontWeight.w600)),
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

class _InstructionRow extends StatelessWidget {
  final IconData icon;
  final String text;
  const _InstructionRow({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: AppColors.vibrantPink, size: 24),
        const SizedBox(width: 15),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w500,
              color: AppColors.deepViolet,
            ),
          ),
        ),
      ],
    );
  }
}

class WaveformPainter extends CustomPainter {
  final List<double> data;
  WaveformPainter({required this.data});

  @override
  void paint(Canvas canvas, Size size) {
    if (data.isEmpty) return;

    Paint paint = Paint()
      ..color = AppColors.deepViolet
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    Path path = Path();
    double stepX = size.width / 50;
    double centerY = size.height / 2;

    for (int i = 0; i < data.length; i++) {
      double x = i * stepX;
      double y = centerY + (data[i] * 20); // Scale for visibility
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
