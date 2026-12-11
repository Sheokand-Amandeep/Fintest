import 'package:material_ui/material_ui.dart';

/// Centralized UI constants for consistent styling across the app.
/// This file contains common spacing, sizing, and styling values
/// to maintain design consistency and improve maintainability.
class UIConstants {
  // Border Radius
  static const double radiusSmall = 8.0;
  static const double radiusMedium = 12.0;
  static const double radiusLarge = 16.0;
  static const double radiusXLarge = 20.0;
  static const double radiusXXLarge = 24.0;
  static const double radiusCircular = 28.0;

  // Padding
  static const double paddingXS = 4.0;
  static const double paddingS = 8.0;
  static const double paddingM = 12.0;
  static const double paddingL = 16.0;
  static const double paddingXL = 20.0;
  static const double paddingXXL = 24.0;
  static const double paddingXXXL = 32.0;

  // Margins
  static const double marginXS = 2.0;
  static const double marginS = 4.0;
  static const double marginM = 8.0;
  static const double marginL = 12.0;
  static const double marginXL = 16.0;
  static const double marginXXL = 24.0;

  // Icon Sizes
  static const double iconXS = 14.0;
  static const double iconS = 16.0;
  static const double iconM = 18.0;
  static const double iconL = 20.0;
  static const double iconXL = 24.0;
  static const double iconXXL = 32.0;
  static const double iconXXXL = 64.0;

  // Spacing
  static const double spacingXS = 2.0;
  static const double spacingS = 4.0;
  static const double spacingM = 8.0;
  static const double spacingL = 12.0;
  static const double spacingXL = 16.0;
  static const double spacingXXL = 20.0;
  static const double spacingXXXL = 24.0;

  // Elevation
  static const double elevationNone = 0.0;
  static const double elevationSmall = 2.0;
  static const double elevationMedium = 4.0;
  static const double elevationLarge = 8.0;

  // Stroke Width
  static const double strokeWidthThin = 1.0;
  static const double strokeWidthMedium = 2.0;
  static const double strokeWidthThick = 3.0;
  static const double strokeWidthXThick = 4.0;

  // Common Edge Insets
  static const EdgeInsets paddingAllS = EdgeInsets.all(paddingS);
  static const EdgeInsets paddingAllM = EdgeInsets.all(paddingM);
  static const EdgeInsets paddingAllL = EdgeInsets.all(paddingL);
  static const EdgeInsets paddingAllXL = EdgeInsets.all(paddingXL);

  static const EdgeInsets paddingHorizontalM = EdgeInsets.symmetric(
    horizontal: paddingM,
  );
  static const EdgeInsets paddingHorizontalL = EdgeInsets.symmetric(
    horizontal: paddingL,
  );
  static const EdgeInsets paddingHorizontalXL = EdgeInsets.symmetric(
    horizontal: paddingXL,
  );
  static const EdgeInsets paddingHorizontalXXL = EdgeInsets.symmetric(
    horizontal: paddingXXL,
  );

  static const EdgeInsets paddingVerticalS = EdgeInsets.symmetric(
    vertical: paddingS,
  );
  static const EdgeInsets paddingVerticalM = EdgeInsets.symmetric(
    vertical: paddingM,
  );
  static const EdgeInsets paddingVerticalL = EdgeInsets.symmetric(
    vertical: paddingL,
  );
  static const EdgeInsets paddingVerticalXL = EdgeInsets.symmetric(
    vertical: paddingXL,
  );

  static const EdgeInsets marginHorizontalXS = EdgeInsets.symmetric(
    horizontal: marginXS,
  );
  static const EdgeInsets marginHorizontalS = EdgeInsets.symmetric(
    horizontal: marginS,
  );
  static const EdgeInsets marginHorizontalM = EdgeInsets.symmetric(
    horizontal: marginM,
  );
  static const EdgeInsets marginHorizontalL = EdgeInsets.symmetric(
    horizontal: marginL,
  );

  static const EdgeInsets marginVerticalXS = EdgeInsets.symmetric(
    vertical: marginXS,
  );
  static const EdgeInsets marginVerticalS = EdgeInsets.symmetric(
    vertical: marginS,
  );
  static const EdgeInsets marginVerticalM = EdgeInsets.symmetric(
    vertical: marginM,
  );

  // Common Border Radius
  static final BorderRadius borderRadiusSmall = BorderRadius.circular(
    radiusSmall,
  );
  static final BorderRadius borderRadiusMedium = BorderRadius.circular(
    radiusMedium,
  );
  static final BorderRadius borderRadiusLarge = BorderRadius.circular(
    radiusLarge,
  );
  static final BorderRadius borderRadiusXLarge = BorderRadius.circular(
    radiusXLarge,
  );
  static final BorderRadius borderRadiusXXLarge = BorderRadius.circular(
    radiusXXLarge,
  );
  static final BorderRadius borderRadiusCircular = BorderRadius.circular(
    radiusCircular,
  );

  // Common Box Shadows
  static List<BoxShadow> shadowForColor(Color color, {double alpha = 0.1}) {
    return [
      BoxShadow(
        color: color.withValues(alpha: alpha),
        blurRadius: 8,
        offset: const Offset(0, 2),
      ),
    ];
  }

  // Animation Durations
  static const Duration durationFast = Duration(milliseconds: 150);
  static const Duration durationNormal = Duration(milliseconds: 300);
  static const Duration durationSlow = Duration(milliseconds: 500);
}
