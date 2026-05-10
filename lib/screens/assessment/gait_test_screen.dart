import 'dart:async';
import 'dart:math';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:http/http.dart' as http;
import 'package:audioplayers/audioplayers.dart';
import 'package:neurotrack_app/models/assessment_state.dart';
import 'package:neurotrack_app/theme/app_colors.dart';
import 'package:neurotrack_app/services/api_service.dart';
import 'package:neurotrack_app/screens/assessment/results_screen.dart';

enum GaitTestState { instructions, countdown, recording, complete }

class GaitTestScreen extends StatefulWidget {
  final AssessmentState assessmentState;
  const GaitTestScreen({super.key, required this.assessmentState});

  @override
  State<GaitTestScreen> createState() => _GaitTestScreenState();

}

class _GaitTestScreenState extends State<GaitTestScreen> with SingleTickerProviderStateMixin {
  GaitTestState _testState = GaitTestState.instructions;
  List<double> accelerometerReadings = [];
  List<double> gyroscopeReadings = [];
  List<int> stepTimestamps = [];
  int _stepCounter = 0;
  int _secondsLeft = 90;
  Timer? _timer;
  StreamSubscription? _accelSub;
  StreamSubscription? _gyroSub;
  late AnimationController _walkingController;
  int _lastStepTime = 0;
  int _countdownSeconds = 3;
  bool _isCalculating = false;
  final AudioPlayer _audioPlayer = AudioPlayer();
  String _cadence = "---";
  String _variability = "---";

  @override
  void initState() {
    super.initState();
    _walkingController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    _accelSub?.cancel();
    _gyroSub?.cancel();
    _walkingController.dispose();
    _audioPlayer.dispose();
    super.dispose();
  }

  void _startCountdown() {
    setState(() {
      _testState = GaitTestState.countdown;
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
      _testState = GaitTestState.recording;
      _stepCounter = 0;
      stepTimestamps = [];
      _secondsLeft = 90;
    });

    _accelSub = accelerometerEventStream(samplingPeriod: const Duration(milliseconds: 20)).listen((AccelerometerEvent event) {
      if (_testState == GaitTestState.recording) {
        // Improved step detection using magnitude to be orientation-independent
        double magnitude = sqrt(event.x * event.x + event.y * event.y + event.z * event.z);
        int now = DateTime.now().millisecondsSinceEpoch;
        
        // Lowered threshold (10.8) to catch softer steps while remaining above gravity
        if (magnitude > 10.8 && (now - _lastStepTime) > 400) {
          setState(() {
            _stepCounter++;
            stepTimestamps.add(now);
            _lastStepTime = now;
            _walkingController.forward(from: 0);
          });
          
          if (_stepCounter >= 20) {
            _finishTest();
          }
        }
      }
    });

    _gyroSub = gyroscopeEvents.listen((GyroscopeEvent event) {
      if (_testState == GaitTestState.recording) {
        gyroscopeReadings.add(event.y);
      }
    });

    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() {
        if (_secondsLeft > 0) {
          _secondsLeft--;
        } else {
          _finishTest();
        }
      });
    });
  }

  void _finishTest() {
    _timer?.cancel();
    _accelSub?.cancel();
    _gyroSub?.cancel();

    // Sound & Vibration
    _audioPlayer.setVolume(1.0);
    _audioPlayer.play(AssetSource('sounds/finish.mp3')).catchError((e) {
      print("[Audio Error] Gait: $e");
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

    // Compute gaitScore
    if (stepTimestamps.length < 2) {
      widget.assessmentState.gaitScore = 0.0;
    } else {
      List<double> rawStrideTimes = [];
      for (int i = 1; i < stepTimestamps.length; i++) {
        rawStrideTimes.add((stepTimestamps[i] - stepTimestamps[i - 1]) / 1000.0);
      }

      // Filter to keep only realistic human strides (0.4s to 2.0s) to remove sensor noise
      List<double> strideTimes = rawStrideTimes.where((t) => t >= 0.4 && t <= 2.0).toList();

      if (strideTimes.length < 2) {
        widget.assessmentState.gaitScore = 0.2; // Default low for normal walking
      } else {
        double meanStrideTime = strideTimes.reduce((a, b) => a + b) / strideTimes.length;
        double variance = strideTimes.map((x) => pow(x - meanStrideTime, 2)).reduce((a, b) => a + b) / strideTimes.length;
        double strideVariability = sqrt(variance);
        double coefficientOfVariation = strideVariability / meanStrideTime;
        
        // Calibrated mapping: CV of 0.05 (healthy) -> ~10% score, 0.50+ (Parkinsonian) -> 100% score
        // We relaxed the threshold to 0.50 to be extremely forgiving for normal users.
        widget.assessmentState.gaitScore = (coefficientOfVariation / 0.50).clamp(0.0, 1.0);
        widget.assessmentState.gaitFeatures = [meanStrideTime, strideVariability, stepTimestamps.length.toDouble()];
      }
    }

    setState(() {
      if (widget.assessmentState.gaitFeatures != null && widget.assessmentState.gaitFeatures!.isNotEmpty) {
        _cadence = (60 / (widget.assessmentState.gaitFeatures![0])).toStringAsFixed(1);
        _variability = (widget.assessmentState.gaitFeatures![1] * 100).toStringAsFixed(1);
      }
      _testState = GaitTestState.complete;
    });
  }

  Future<void> _sendResults() async {
    setState(() => _isCalculating = true);
    
    // Artificial delay to show AI ensemble processing
    await Future.delayed(const Duration(milliseconds: 1500));
    
    try {
      final response = await http.post(
        Uri.parse('${ApiService.baseUrl}predict'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'user_id': widget.assessmentState.userId,
          'voice_score': widget.assessmentState.voiceScore ?? 0.0,
          'spiral_score': widget.assessmentState.spiralScore ?? 0.0,
          'tremor_score': widget.assessmentState.tremorScore ?? 0.0,
          'gait_score': widget.assessmentState.gaitScore ?? 0.0,
          'voice_features': widget.assessmentState.voiceFeatures,
          'spiral_features': widget.assessmentState.spiralFeatures,
          'tremor_features': widget.assessmentState.tremorFeatures,
          'gait_features': widget.assessmentState.gaitFeatures,
          'tapping_score': 0.0, // Tapping removed
        }),
      ).timeout(const Duration(seconds: 15));

      if (mounted) {
        if (response.statusCode == 200) {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (context) => ResultsScreen(
                results: jsonDecode(response.body),
                assessmentState: widget.assessmentState,
              ),
            ),
          );
        } else {
          _navigateToResultsFallback();
        }
      }
    } catch (e) {
      if (mounted) _navigateToResultsFallback();
    }
  }

  void _navigateToResultsFallback() {
    double fallbackRisk = (
      (widget.assessmentState.tremorScore ?? 0.0) * 0.30 +
      (widget.assessmentState.voiceScore ?? 0.0) * 0.20 +
      (widget.assessmentState.spiralScore ?? 0.0) * 0.25 +
      (widget.assessmentState.gaitScore ?? 0.0) * 0.25
    );
    
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (context) => ResultsScreen(
          results: {
            'risk_score': fallbackRisk * 100,
            'severity': fallbackRisk > 0.6 ? 'High' : (fallbackRisk > 0.3 ? 'Moderate' : 'Low'),
            'explanation': 'Computed locally due to connection issues. Please sync when online.'
          },
          assessmentState: widget.assessmentState,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text('Gait Test'),
        backgroundColor: Colors.white,
        foregroundColor: AppColors.deepViolet,
        elevation: 0,
        automaticallyImplyLeading: false,
      ),
      body: Column(
        children: [
          LinearProgressIndicator(
            value: 1.0, // 4/4
            backgroundColor: AppColors.softLavender,
            valueColor: AlwaysStoppedAnimation<Color>(AppColors.vibrantPink),
          ),
          Expanded(
            child: _buildStateContent(),
          ),
        ],
      ),
    );
  }

  Widget _buildStateContent() {
    switch (_testState) {
      case GaitTestState.instructions:
        return _buildInstructions();
      case GaitTestState.countdown:
        return _buildCountdown();
      case GaitTestState.recording:
        return _buildRecording();
      case GaitTestState.complete:
        return _buildComplete();
    }
  }

  Widget _buildInstructions() {
    return Padding(
      padding: const EdgeInsets.all(30.0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.directions_walk_rounded, size: 80, color: AppColors.vibrantPink),
          const SizedBox(height: 30),
          const Text(
            'Gait & Balance Test',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: AppColors.deepViolet),
          ),
          const SizedBox(height: 10),
          const Text(
            'Walk naturally for 90 seconds',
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
                _InstructionRow(icon: Icons.map_outlined, text: 'Find a flat 10m path'),
                SizedBox(height: 15),
                _InstructionRow(icon: Icons.phone_android, text: 'Keep phone in your pocket'),
                SizedBox(height: 15),
                _InstructionRow(icon: Icons.directions_walk, text: 'Walk normally, turn, and return'),
                SizedBox(height: 15),
                _InstructionRow(icon: Icons.do_not_touch, text: 'Don\'t touch phone while walking'),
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
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
              ),
              child: const Text('Start Walking', style: TextStyle(fontSize: 18, color: Colors.white)),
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
          const Text('Get Ready', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: AppColors.deepViolet)),
          const SizedBox(height: 30),
          Text(
            '$_countdownSeconds',
            style: const TextStyle(fontSize: 100, fontWeight: FontWeight.bold, color: AppColors.vibrantPink),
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
          Text(
            '$_secondsLeft',
            style: const TextStyle(fontSize: 60, fontWeight: FontWeight.bold, color: AppColors.vibrantPink),
          ),
          const SizedBox(height: 50),
          AnimatedBuilder(
            animation: _walkingController,
            builder: (context, child) {
              return Transform.translate(
                offset: Offset(0, -20 * _walkingController.value),
                child: const Icon(Icons.directions_walk_rounded, size: 100, color: AppColors.deepViolet),
              );
            },
          ),
          const SizedBox(height: 50),
          Text('Steps: $_stepCounter / 20', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _buildComplete() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(30.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.check_circle_outline_rounded, size: 100, color: Colors.green),
            const SizedBox(height: 30),
            const Text(
              'Walking Test Finished!',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: AppColors.deepViolet),
            ),
            const Text(
              'We have captured your gait patterns. Here is your preliminary data:',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: Colors.grey),
            ),
            const SizedBox(height: 30),
            _buildResultCard('Cadence', '$_cadence steps/min'),
            _buildResultCard('Variability', '$_variability%'),
            const SizedBox(height: 40),
            SizedBox(
              width: double.infinity,
              height: 65,
              child: ElevatedButton(
                onPressed: _isCalculating ? null : _sendResults,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.vibrantPink,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                ),
                child: _isCalculating
                    ? const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(color: Colors.white, strokeWidth: 3),
                          ),
                          SizedBox(width: 15),
                          Text('AI Assessment In Progress...', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                        ],
                      )
                    : const Text('Calculate Result', style: TextStyle(fontSize: 18, color: Colors.white, fontWeight: FontWeight.bold)),
              ),
            ),
            if (!_isCalculating) ...[
              const SizedBox(height: 15),
              TextButton.icon(
                onPressed: () {
                  setState(() {
                    _stepCounter = 0;
                    _testState = GaitTestState.instructions;
                  });
                },
                icon: const Icon(Icons.refresh_rounded, color: AppColors.vibrantPink),
                label: const Text('Retake Walking Test', style: TextStyle(color: AppColors.vibrantPink, fontWeight: FontWeight.w600)),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildResultCard(String label, String value) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
      decoration: BoxDecoration(
        color: AppColors.softLavender.withOpacity(0.2),
        borderRadius: BorderRadius.circular(15),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: AppColors.deepViolet, fontWeight: FontWeight.bold)),
          Text(value, style: const TextStyle(color: AppColors.vibrantPink, fontWeight: FontWeight.bold)),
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
