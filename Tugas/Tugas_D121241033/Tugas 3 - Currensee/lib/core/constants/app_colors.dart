import 'package:material_ui/material_ui.dart';

/// Brand and semantic color tokens for CurrenSee.
class AppColors {
  AppColors._();

  // Core palette
  static const Color primary = Color(0xFF172554); // Deep Navy
  static const Color secondary = Color(0xFF3B82F6); // Blue
  static const Color background = Color(0xFFF8FAFC); // Soft White
  static const Color surface = Color(0xFFFFFFFF); // White
  static const Color textPrimary = Color(0xFF0F172A); // Dark Slate
  static const Color textSecondary = Color(0xFF64748B); // Slate 500
  static const Color positive = Color(0xFF16A34A); // Green 600
  static const Color negative = Color(0xFFDC2626); // Red 600

  // Light mode supporting surfaces & borders
  static const Color surfaceMuted = Color(0xFFF1F5F9);
  static const Color borderLight = Color(0xFFE2E8F0);
  static const Color primaryContainerLight = Color(0xFFDBEAFE);
  static const Color positiveContainerLight = Color(0xFFDCFCE7);
  static const Color negativeContainerLight = Color(0xFFFEE2E2);

  // Dark mode palette
  static const Color darkBackground = Color(0xFF090F24);
  static const Color darkSurface = Color(0xFF111C3A);
  static const Color darkSurfaceMuted = Color(0xFF1A284E);
  static const Color darkBorder = Color(0xFF243561);
  static const Color darkTextPrimary = Color(0xFFF8FAFC);
  static const Color darkTextSecondary = Color(0xFF94A3B8);
  static const Color darkPrimaryContainer = Color(0xFF1E3A8A);
  static const Color darkPositiveContainer = Color(0xFF14532D);
  static const Color darkNegativeContainer = Color(0xFF7F1D1D);
}
