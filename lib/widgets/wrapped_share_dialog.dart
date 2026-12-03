import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../colors/app_colors.dart';
import '../services/user_library_service.dart';

/// Exibe um card visual estilo Stories com o resumo do AniPulse Wrapped do usuário.
Future<void> showWrappedShareDialog(
  BuildContext context,
  UserLibraryService service,
) {
  final profile = service.profile;
  final entries = service.allEntries;
  final totalEpisodes = entries
      .where((e) => !e.isManga)
      .fold<int>(0, (acc, e) => acc + e.progress);
  final totalChapters = entries
      .where((e) => e.isManga)
      .fold<int>(0, (acc, e) => acc + e.progress);
  final totalHours = (totalEpisodes * 24) / 60.0;
  final timeLabel =
      totalHours >= 24
          ? '${(totalHours / 24).toStringAsFixed(1)} dias'
          : '${totalHours.toStringAsFixed(1)} horas';
  final avg = service.averageUserScore;
  final topFavs = service.favorites.take(3).toList();

  final shareText = StringBuffer()
    ..writeln('✨ Meu AniPulse Wrapped ✨')
    ..writeln('${profile.displayName} (${profile.handle})')
    ..writeln('🎬 ${service.totalCount} obras na lista • ${service.completedCount} concluídas')
    ..writeln('⏱️ $timeLabel assistidas ($totalEpisodes eps) • 📖 $totalChapters caps')
    ..writeln(avg != null ? '⭐ Nota média: ${avg.toStringAsFixed(1)}/10' : '')
    ..writeln(
      topFavs.isNotEmpty
          ? '❤️ Favoritos: ${topFavs.map((f) => f.title).join(', ')}'
          : '',
    )
    ..writeln('#AniPulse');

  return showDialog<void>(
    context: context,
    builder:
        (ctx) => Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.all(20),
          child: Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF15122B), Color(0xFF0A0D18), Color(0xFF0E1D2D)],
              ),
              borderRadius: BorderRadius.circular(26),
              border: Border.all(
                color: AppColors.accent.withValues(alpha: 0.65),
                width: 1.5,
              ),
              boxShadow: AppColors.elevatedShadow,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.accent.withValues(alpha: 0.22),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Text(
                        'ANIPULSE WRAPPED',
                        style: TextStyle(
                          color: AppColors.accentSoft,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.0,
                        ),
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      onPressed: () => Navigator.pop(ctx),
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(
                        Icons.close_rounded,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  profile.displayName,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Text(
                  profile.handle,
                  style: const TextStyle(
                    color: AppColors.cyan,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    _statPill('Tempo', timeLabel, AppColors.cyan),
                    const SizedBox(width: 8),
                    _statPill('Obras', '${service.totalCount}', AppColors.accentSoft),
                    const SizedBox(width: 8),
                    _statPill(
                      'Média',
                      avg != null ? '${avg.toStringAsFixed(1)} ★' : '—',
                      AppColors.gold,
                    ),
                  ],
                ),
                if (topFavs.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  const Text(
                    'TOP FAVORITOS',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ...topFavs.map(
                    (f) => Padding(
                      padding: const EdgeInsets.only(bottom: 5),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.favorite_rounded,
                            size: 14,
                            color: AppColors.accent,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              f.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () async {
                      await Clipboard.setData(
                        ClipboardData(text: shareText.toString().trim()),
                      );
                      if (!ctx.mounted) return;
                      Navigator.pop(ctx);
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Resumo do AniPulse Wrapped copiado! Cole no WhatsApp ou Stories.',
                          ),
                          backgroundColor: AppColors.surfaceLight,
                        ),
                      );
                    },
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.accent,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: const Icon(Icons.share_rounded, size: 18),
                    label: const Text(
                      'Copiar para Compartilhar',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
  );
}

Widget _statPill(String label, String value, Color color) {
  return Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
      decoration: BoxDecoration(
        color: AppColors.surface.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: color,
              fontSize: 15,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    ),
  );
}
