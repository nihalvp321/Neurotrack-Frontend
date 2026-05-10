import 'package:flutter/material.dart';
import '../../models/assessment_state.dart';
import '../../theme/app_colors.dart';
import 'voice_test_screen.dart';

class PreAssessmentScreen extends StatelessWidget {
  final String email;
  final AssessmentState assessmentState;

  const PreAssessmentScreen({
    super.key, 
    required this.email,
    required this.assessmentState,
  });

  @override
  Widget build(BuildContext context) {
    assessmentState.userId = email;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text('Before you begin'),
        backgroundColor: Colors.white,
        foregroundColor: AppColors.deepViolet,
        elevation: 0,
      ),
      body: Column(
        children: [
          LinearProgressIndicator(
            value: 0.0,
            backgroundColor: AppColors.softLavender,
            valueColor: AlwaysStoppedAnimation<Color>(AppColors.vibrantPink),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(25.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Assessment Overview',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: AppColors.deepViolet,
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'We will guide you through 4 short tests to evaluate your motor and vocal patterns.',
                    style: TextStyle(fontSize: 13, color: Colors.grey),
                  ),
                  const SizedBox(height: 30),
                  _buildTestItem(
                    Icons.mic_none_rounded, 
                    'Voice Test', 
                    'Record a steady "AAAAA" sound for 5 seconds. Analyzes vocal stability and tremors.',
                    '1 min'
                  ),
                  _buildTestItem(
                    Icons.gesture_rounded, 
                    'Spiral Drawing', 
                    'Trace the spiral pattern on the screen. Measures fine motor control and micro-graphia.',
                    '1 min'
                  ),
                  _buildTestItem(
                    Icons.vibration_rounded, 
                    'Tremor Test', 
                    'Hold the phone flat on your palm for 10 seconds. Detects resting tremors using sensors.',
                    '1 min'
                  ),
                  _buildTestItem(
                    Icons.directions_walk_rounded, 
                    'Gait Walking', 
                    'Walk 10 meters with the phone in your pocket. Evaluates walking symmetry and stride.',
                    '2 min'
                  ),
                  const SizedBox(height: 30),
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: AppColors.softLavender.withOpacity(0.3),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppColors.softLavender),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.lightbulb_outline, color: AppColors.indigo),
                        SizedBox(width: 15),
                        Expanded(
                          child: Text(
                            'Tip: Find a quiet room and ensure you have clear space to walk safely.',
                            style: TextStyle(
                              fontSize: 14,
                              color: AppColors.indigo,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Center(
                    child: Text(
                      'Total estimated time: ~5 minutes',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.grey,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(25.0),
            child: SizedBox(
              width: double.infinity,
              height: 55,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => VoiceTestScreen(
                        assessmentState: assessmentState,
                      ),
                    ),
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.deepViolet,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15),
                  ),
                ),
                child: const Text(
                  'Begin Assessment',
                  style: TextStyle(fontSize: 16, color: Colors.white),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTestItem(IconData icon, String title, String description, String duration) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 25.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.softLavender.withOpacity(0.5),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: AppColors.deepViolet),
          ),
          const SizedBox(width: 15),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: AppColors.deepViolet,
                      ),
                    ),
                    Text(
                      duration,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.grey,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  description,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey[600],
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
