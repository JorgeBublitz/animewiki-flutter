import 'package:flutter/material.dart';

/// Paleta oficial do AniPulse (Obsidian Dark + Coral Accent + Warm Gold).
/// Mantém aliases legados (`cor1`..`cor5`) para compatibilidade com todos os widgets.
class AppColors {
  // Nova paleta semântica AniPulse
  static const Color bg = Color(0xFF0B0E17);
  static const Color surface = Color(0xFF131826);
  static const Color surfaceLight = Color(0xFF1C2338);
  static const Color border = Color(0xFF252E47);
  static const Color accent = Color(0xFFFF4D6D);
  static const Color accentSoft = Color(0xFFFF758F);
  static const Color gold = Color(0xFFFBBF24);
  static const Color emerald = Color(0xFF10B981);
  static const Color success = emerald;
  static const Color textPrimary = Color(0xFFF8FAFC);
  static const Color textSecondary = Color(0xFF94A3B8);

  // Aliases legados mapeados para o novo sistema visual
  static const Color cor1 = bg;
  static const Color cor2 = surface;
  static const Color cor3 = surfaceLight;
  static const Color cor4 = accent;
  static const Color cor5 = bg;

  static const Color textMuted = textSecondary;
  static const Color primary = accent;
  static const Color secondary = accentSoft;

  static List<BoxShadow> get cardShadow => [
    BoxShadow(
      color: Colors.black.withValues(alpha: 0.35),
      blurRadius: 12,
      offset: const Offset(0, 4),
    ),
  ];

  static List<BoxShadow> get elevatedShadow => [
    BoxShadow(
      color: Colors.black.withValues(alpha: 0.45),
      blurRadius: 18,
      offset: const Offset(0, 8),
    ),
  ];
}
