import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/rendering.dart';
import 'dart:async';
import 'dart:math';
import 'package:audioplayers/audioplayers.dart';
import 'dart:ui' as ui;
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../services/api_service.dart';
import '../../models/assessment_state.dart';
import '../../theme/app_colors.dart';
import 'tremor_test_screen.dart';

enum SpiralTestState { instructions, countdown, drawing, processing, complete }

class SpiralTestScreen extends StatefulWidget {
  final AssessmentState assessmentState;
  const SpiralTestScreen({super.key, required this.assessmentState});

  @override
  State<SpiralTestScreen> createState() => _SpiralTestScreenState();
}

class _SpiralTestScreenState extends State<SpiralTestScreen> {
  SpiralTestState _testState = SpiralTestState.instructions;
  final List<Offset?> _points = [];
  final AudioPlayer _audioPlayer = AudioPlayer();
  List<double> pressureValues = [];
  List<int> drawTimestamps = [];
  double _tremorIndex = 0.0;
  int _countdownSeconds = 3;
  Timer? _timer;
  final GlobalKey _boundaryKey = GlobalKey();
  String _rmsError = "---";
  String _tremorIdx = "---";
  String _avgVelocity = "---";

  @override
  void dispose() {
    _audioPlayer.dispose();
    _timer?.cancel();
    super.dispose();
  }

  void _startCountdown() {
    setState(() {
      _testState = SpiralTestState.countdown;
      _countdownSeconds = 3;
    });

    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() {
        if (_countdownSeconds > 1) {
          _countdownSeconds--;
        } else {
          _timer?.cancel();
          _startDrawing();
        }
      });
    });
  }

  void _startDrawing() {
    setState(() {
      _testState = SpiralTestState.drawing;
      _points.clear();
      pressureValues = [];
      drawTimestamps = [];
    });
  }

  void _calculateTremorIndex() {
    if (_points.length < 2) return;
    
    double totalDev = 0;
    for (int i = 0; i < _points.length - 1; i++) {
      if (_points[i+1] == null || _points[i] == null) continue;
      double dist = (_points[i+1]! - _points[i]!).distance;
      totalDev += dist;
    }
    
    double meanDist = totalDev / (_points.length - 1);
    double variance = 0;
    for (int i = 0; i < _points.length - 1; i++) {
      if (_points[i+1] == null || _points[i] == null) continue;
      double dist = (_points[i+1]! - _points[i]!).distance;
      variance += pow(dist - meanDist, 2);
    }
    
    setState(() {
      _tremorIndex = sqrt(variance / (_points.length - 1));
    });
  }

  Future<void> _finishTest() async {
    try {
      // 1. Capture the drawing as an image FIRST while the widget is still visible
      RenderRepaintBoundary boundary = _boundaryKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
      ui.Image image = await boundary.toImage(pixelRatio: 3.0);
      
      final directory = await getTemporaryDirectory();
      final path = '${directory.path}/spiral_test_${DateTime.now().millisecondsSinceEpoch}.png';
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      final buffer = byteData!.buffer.asUint8List();
      final file = File(path);
      await file.writeAsBytes(buffer);

      // 2. Now show the processing UI
      setState(() {
        _testState = SpiralTestState.processing;
      });

      // Artificial delay to show processing state (ML inference feedback)
      await Future.delayed(const Duration(milliseconds: 1500));

      // 3. Upload to ML backend
      final prefs = await SharedPreferences.getInstance();
      final email = prefs.getString('user_email') ?? "anonymous";
      
      final result = await ApiService.predictSpiral(email, path);

      if (result != null && mounted) {
        setState(() {
          widget.assessmentState.spiralScore = result['score'];
          widget.assessmentState.spiralFeatures = List<double>.from(result['features']);
          _rmsError = (result['features'][0] as num).toStringAsFixed(2);
          _tremorIdx = (result['features'][5] as num).toStringAsFixed(2);
          _avgVelocity = (result['features'][10] as num).toStringAsFixed(1);
          _testState = SpiralTestState.complete;
        });

        // Sound & Vibration
        _audioPlayer.setVolume(1.0);
        _audioPlayer.play(AssetSource('sounds/finish.mp3')).catchError((e) {
          print("[Audio Error] Spiral: $e");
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
      } else {
        throw Exception("Prediction failed");
      }
    } catch (e) {
      print("Error during spiral processing: $e");
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to analyze drawing. Using local estimate.')),
        );
        double spiralScore = (_tremorIndex / 5.0).clamp(0.0, 1.0);
        widget.assessmentState.spiralScore = spiralScore;
        setState(() {
          _testState = SpiralTestState.complete;
        });
      }
    }

    // Auto-navigation removed to allow manual review and restart
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text('Spiral Drawing'),
        backgroundColor: Colors.white,
        foregroundColor: AppColors.deepViolet,
        elevation: 0,
        automaticallyImplyLeading: false,
      ),
      body: Column(
        children: [
          LinearProgressIndicator(
            value: 0.5, // 2/4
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
      case SpiralTestState.instructions:
        return _buildInstructions();
      case SpiralTestState.countdown:
        return _buildCountdown();
      case SpiralTestState.drawing:
        return _buildDrawing();
      case SpiralTestState.processing:
        return _buildProcessing();
      case SpiralTestState.complete:
        return _buildComplete();
    }
  }

  Widget _buildInstructions() {
    return Padding(
      padding: const EdgeInsets.all(30.0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.gesture_rounded, size: 80, color: AppColors.vibrantPink),
          const SizedBox(height: 30),
          const Text(
            'Spiral Drawing Test',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: AppColors.deepViolet),
          ),
          const SizedBox(height: 10),
          const Text(
            'Trace the pattern accurately',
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
                _InstructionRow(icon: Icons.touch_app, text: 'Use your index finger'),
                SizedBox(height: 15),
                _InstructionRow(icon: Icons.center_focus_strong, text: 'Start from the center dot'),
                SizedBox(height: 15),
                _InstructionRow(icon: Icons.edit_road, text: 'Follow the grey line slowly'),
                SizedBox(height: 15),
                _InstructionRow(icon: Icons.back_hand_rounded, text: 'Keep finger on screen until done'),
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
              child: const Text('Start Drawing', style: TextStyle(fontSize: 18, color: Colors.white)),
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

  Widget _buildDrawing() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(20.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Tremor Index: ${_tremorIndex.toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.bold)),
              TextButton(onPressed: () => setState(() => _points.clear()), child: const Text('Clear')),
            ],
          ),
        ),
        Expanded(
          child: GestureDetector(
            onPanUpdate: (details) {
              setState(() {
                RenderBox renderBox = context.findRenderObject() as RenderBox;
                Offset localPosition = renderBox.globalToLocal(details.globalPosition);
                _points.add(localPosition);
                _calculateTremorIndex();
              });
            },
            onPanEnd: (_) => setState(() => _points.add(null)),
            child: Container(
              width: double.infinity,
              color: Colors.white,
              child: RepaintBoundary(
                key: _boundaryKey,
                child: CustomPaint(painter: SpiralPainter(points: _points, templateOnly: false)),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(30.0),
          child: SizedBox(
            width: double.infinity,
            height: 55,
            child: ElevatedButton(
              onPressed: _points.isEmpty ? null : _finishTest,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.deepViolet,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
              ),
              child: const Text('Done', style: TextStyle(fontSize: 18, color: Colors.white)),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildProcessing() {
    return const Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircularProgressIndicator(color: AppColors.vibrantPink),
          SizedBox(height: 20),
          Text('Analyzing spiral pattern...', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.deepViolet)),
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
            'Spiral Test Complete',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 30),
          _buildResultCard('RMS Error', '$_rmsError px'),
          _buildResultCard('Tremor Index', _tremorIdx),
          _buildResultCard('Avg Velocity', '$_avgVelocity px/s'),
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
                          builder: (context) => TremorTestScreen(
                            assessmentState: widget.assessmentState,
                          ),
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
                      _points.clear();
                      _testState = SpiralTestState.instructions;
                    });
                  },
                  icon: const Icon(Icons.refresh_rounded, color: AppColors.vibrantPink),
                  label: const Text('Retake Spiral Test', style: TextStyle(color: AppColors.vibrantPink, fontWeight: FontWeight.w600)),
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
          Text(value, style: const TextStyle(color: AppColors.deepViolet, fontWeight: FontWeight.bold)),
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

class SpiralPainter extends CustomPainter {
  final List<Offset?> points;
  final bool templateOnly;
  SpiralPainter({required this.points, required this.templateOnly});

  @override
  void paint(Canvas canvas, Size size) {
    Paint templatePaint = Paint()
      ..color = Colors.grey.withOpacity(0.2)
      ..strokeWidth = 10.0
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    Paint userPaint = Paint()
      ..color = AppColors.vibrantPink
      ..strokeWidth = 4.0
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    double centerX = size.width / 2;
    double centerY = size.height / 2;

    Path templatePath = Path();
    for (double i = 0; i < 4 * 2 * pi; i += 0.1) {
      double r = 5 * i;
      double x = centerX + r * cos(i);
      double y = centerY + r * sin(i);
      if (i == 0) {
        templatePath.moveTo(x, y);
      } else {
        templatePath.lineTo(x, y);
      }
    }
    canvas.drawPath(templatePath, templatePaint);

    if (!templateOnly && points.isNotEmpty) {
      Path userPath = Path();
      bool isMoving = false;
      for (int i = 0; i < points.length; i++) {
        if (points[i] != null) {
          if (!isMoving) {
            userPath.moveTo(points[i]!.dx, points[i]!.dy);
            isMoving = true;
          } else {
            userPath.lineTo(points[i]!.dx, points[i]!.dy);
          }
        } else {
          isMoving = false;
        }
      }
      canvas.drawPath(userPath, userPaint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
