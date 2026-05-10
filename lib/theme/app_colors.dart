import 'package:flutter/material.dart';

class AppColors {
  static const Color deepViolet = Color(0xFF4B0082);
  static const Color indigo = Color(0xFF3F51B5);
  static const Color vibrantPink = Color(0xFFFF1493);
  static const Color magenta = Color(0xFFFF00FF);
  static const Color softLavender = Color(0xFFE6E6FA);
  static const Color pureWhite = Color(0xFFFFFFFF);

  // Gradients
  static const LinearGradient primaryGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [deepViolet, vibrantPink],
  );

  static const LinearGradient accentGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [indigo, magenta],
  );
}
