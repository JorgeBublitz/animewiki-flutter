import 'package:flutter/material.dart';

/// Paleta oficial AniPulse v2 (Midnight Obsidian + Electric Indigo + Cyan Glow + Warm Amber).
/// Mantém aliases legados (`cor1`..`cor5`) para compatibilidade com todos os widgets.
class AppColors {
  // Paleta semântica Midnight Obsidian
  static const Color bg = Color(0xFF08090D);
  static const Color surface = Color(0xFF11131C);
  static const Color surfaceLight = Color(0xFF1A1D2B);
  static const Color border = Color(0xFF262B3E);
  static const Color accent = Color(0xFF7C5CFF);
  static const Color accentSoft = Color(0xFFA78BFA);
  static const Color cyan = Color(0xFF38BDF8);
  static const Color gold = Color(0xFFF59E0B);
  static const Color emerald = Color(0xFF22C55E);
  static const Color success = emerald;
  static const Color rose = Color(0xFFF43F5E);
  static const Color textPrimary = Color(0xFFF4F6FA);
  static const Color textSecondary = Color(0xFF8F98B0);

  // Aliases legados mapeados para o sistema visual atual
  static const Color cor1 = bg;
  static const Color cor2 = surface;
  static const Color cor3 = surfaceLight;
  static const Color cor4 = accent;
  static const Color cor5 = bg;

  static const Color textMuted = textSecondary;
  static const Color primary = accent;
  static const Color secondary = cyan;

  static List<BoxShadow> get cardShadow => [
    BoxShadow(
      color: Colors.black.withValues(alpha: 0.4),
      blurRadius: 14,
      offset: const Offset(0, 6),
    ),
  ];

  static List<BoxShadow> get elevatedShadow => [
    BoxShadow(
      color: Colors.black.withValues(alpha: 0.55),
      blurRadius: 22,
      offset: const Offset(0, 10),
    ),
  ];
}
