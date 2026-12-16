import 'package:flutter/material.dart';

class AppColors {
  // Official Brand Palette Extracted from FleaMarket Riobamba Emblem
  // Primary Vibrant: Esmeralda Chimborazo (#0E7A77)
  // Primary Dark / Ink: Petróleo Andino (#0A3845)
  static const Color primary = Color(0xFF0E7A77);
  static const Color primaryDark = Color(0xFF0A3845);
  static const Color primaryLight = Color(0xFF5EABA5);
  static const Color primarySoft = Color(0xFFE4F3F2);

  // Secondary / CTA Accent: Terracota Riobamba (#C4551A)
  static const Color secondary = Color(0xFFC4551A);
  static const Color secondaryLight = Color(0xFFE08A3C);
  static const Color secondarySoft = Color(0xFFFDF0E8);

  // Warm Andean Surfaces: Crema Pergamino & Arena (Light)
  static const Color backgroundLight = Color(0xFFF7F5EF);
  static const Color surfaceLight = Color(0xFFFFFFFF);
  static const Color cardLight = Color(0xFFFFFFFF);
  static const Color sand = Color(0xFFEFE9D9);

  // Petróleo Nocturno Andino Palette (Dark Mode)
  static const Color darkBackground = Color(0xFF071820);
  static const Color darkSurface = Color(0xFF0E2631);
  static const Color darkElevated = Color(0xFF153645);
  static const Color darkNavBg = Color(0xFF0B202A);
  static const Color darkBorder = Color(0xFF214A5C);
  static const Color darkPrimary = Color(0xFF2FD1C8);
  static const Color darkSecondary = Color(0xFFEA7B3C);
  static const Color darkTextPrimary = Color(0xFFEFF6F7);
  static const Color darkTextSecondary = Color(0xFF9BB6C0);
  static const Color darkTextMuted = Color(0xFF6D8C98);
  static const Color darkSuccess = Color(0xFF34D399);
  static const Color darkWarning = Color(0xFFFBBF24);
  static const Color darkError = Color(0xFFF87171);

  // Status & Communication Colors (Light)
  static const Color success = Color(0xFF1E7E5A);
  static const Color warning = Color(0xFFD97706);
  static const Color error = Color(0xFFC62828);
  static const Color info = Color(0xFF0277BD);
  static const Color whatsapp = Color(0xFF25D366);
  static const Color whatsappDark = Color(0xFF177E55);

  // Verification Badges
  static const Color verifiedBadge = Color(0xFF0E7A77);
  static const Color pendingBadge = Color(0xFFD97706);
  static const Color rejectedBadge = Color(0xFFC62828);

  // Typography & Borders (Light)
  static const Color textPrimary = Color(0xFF0A3845);
  static const Color textSecondary = Color(0xFF536D7A);
  static const Color textMuted = Color(0xFF7B8E98);
  static const Color border = Color(0xFFE5DFD2);

  // Signature Brand Gradients
  static const LinearGradient brandGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFF0A3845),
      Color(0xFF0E7A77),
    ],
  );

  static const LinearGradient darkBrandGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFF061B24),
      Color(0xFF0D5658),
    ],
  );

  static const LinearGradient terracottaGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFFC4551A),
      Color(0xFFD97224),
    ],
  );

  // Context-aware adaptive theme helpers (Light <-> Petróleo Nocturno Andino)
  static bool isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  static Color bgOf(BuildContext context) =>
      isDark(context) ? darkBackground : backgroundLight;

  static Color surfaceOf(BuildContext context) =>
      isDark(context) ? darkSurface : surfaceLight;

  static Color elevatedOf(BuildContext context) =>
      isDark(context) ? darkElevated : backgroundLight;

  static Color navBgOf(BuildContext context) =>
      isDark(context) ? darkNavBg : surfaceLight;

  static Color borderOf(BuildContext context) =>
      isDark(context) ? darkBorder : border;

  static Color primaryOf(BuildContext context) =>
      isDark(context) ? darkPrimary : primary;

  static Color primaryInkOf(BuildContext context) =>
      isDark(context) ? darkPrimary : primaryDark;

  static Color primarySoftOf(BuildContext context) =>
      isDark(context) ? darkPrimary.withValues(alpha: 0.16) : primarySoft;

  static Color secondaryOf(BuildContext context) =>
      isDark(context) ? darkSecondary : secondary;

  static Color secondarySoftOf(BuildContext context) =>
      isDark(context) ? darkSecondary.withValues(alpha: 0.18) : secondarySoft;

  static Color textPrimaryOf(BuildContext context) =>
      isDark(context) ? darkTextPrimary : textPrimary;

  static Color textSecondaryOf(BuildContext context) =>
      isDark(context) ? darkTextSecondary : textSecondary;

  static Color textMutedOf(BuildContext context) =>
      isDark(context) ? darkTextMuted : textMuted;

  static Color successOf(BuildContext context) =>
      isDark(context) ? darkSuccess : success;

  static Color successSoftOf(BuildContext context) => isDark(context)
      ? darkSuccess.withValues(alpha: 0.16)
      : const Color(0xFFE6F5EE);

  static Color warningOf(BuildContext context) =>
      isDark(context) ? darkWarning : warning;

  static Color warningSoftOf(BuildContext context) => isDark(context)
      ? darkWarning.withValues(alpha: 0.16)
      : const Color(0xFFFFF8E1);

  static Color errorOf(BuildContext context) =>
      isDark(context) ? darkError : error;

  static Color errorSoftOf(BuildContext context) => isDark(context)
      ? darkError.withValues(alpha: 0.16)
      : const Color(0xFFFFEBEE);

  static Color sandOf(BuildContext context) =>
      isDark(context) ? darkElevated : sand;

  static LinearGradient brandGradientOf(BuildContext context) =>
      isDark(context) ? darkBrandGradient : brandGradient;
}
