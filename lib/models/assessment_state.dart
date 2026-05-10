class AssessmentState {
  double? voiceScore;
  double? spiralScore;
  double? tremorScore;
  double? gaitScore;
  String userId = '';
  
  // Store features for the final comprehensive assessment
  List<double>? voiceFeatures;
  List<double>? spiralFeatures;
  List<double>? tremorFeatures;
  List<double>? gaitFeatures;
  
  bool get allComplete =>
    voiceScore != null &&
    spiralScore != null &&
    tremorScore != null &&
    gaitScore != null;
    
  Map<String, double> toMap() => {
    'voice_score': voiceScore!,
    'spiral_score': spiralScore!,
    'tremor_score': tremorScore!,
    'gait_score': gaitScore!,
  };
}
