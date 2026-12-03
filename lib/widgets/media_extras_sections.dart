import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../api_service.dart';
import '../colors/app_colors.dart';
import '../screens/anime/anime_detail_screen.dart';
import '../screens/manga/manga_detail_screen.dart';
import '../utils/app_page_route.dart';

/// Renderiza Trailer Oficial, Onde Assistir (streaming legal), Ordem & Relações da Franquia
/// e Recomendações ("Se você gostou, veja também") em uma única consulta cacheada offline.
class MediaExtrasSections extends StatefulWidget {
  final int mediaId;
  final bool isManga;

  const MediaExtrasSections({
    super.key,
    required this.mediaId,
    required this.isManga,
  });

  @override
  State<MediaExtrasSections> createState() => _MediaExtrasSectionsState();
}

class _MediaExtrasSectionsState extends State<MediaExtrasSections> {
  late Future<
    ({
      String? trailerUrl,
      List<({String site, String url})> streamingLinks,
      List<
        ({
          int id,
          bool isManga,
          String relationLabel,
          String title,
          String coverUrl,
          double score,
          int? year,
        })
      >
      relations,
      List<
        ({
          int id,
          bool isManga,
          String title,
          String coverUrl,
          double score,
          int? year,
        })
      >
      recommendations,
    })
  >
  _extrasFuture;
  bool _opening = false;

  @override
  void initState() {
    super.initState();
    _extrasFuture = ApiService.buscarExtrasObra(
      widget.mediaId,
      isManga: widget.isManga,
    );
  }

  Future<void> _launchExternal(String rawUrl) async {
    final uri = Uri.tryParse(rawUrl);
    if (uri == null) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _openWork({
    required int id,
    required bool isManga,
    required String title,
  }) async {
    if (_opening) return;
    _opening = true;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Abrindo $title...'),
        duration: const Duration(milliseconds: 900),
        backgroundColor: AppColors.surfaceLight,
      ),
    );
    try {
      if (isManga) {
        final m = await ApiService.buscarMangaPorId(id);
        if (!mounted) return;
        if (m != null) AppNav.push(context, MangaDetailScreen(manga: m));
      } else {
        final a = await ApiService.buscarAnimePorId(id);
        if (!mounted) return;
        if (a != null) AppNav.push(context, AnimeDetailScreen(anime: a));
      }
    } finally {
      _opening = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder(
      future: _extrasFuture,
      builder: (context, snapshot) {
        final data = snapshot.data;
        if (data == null) return const SizedBox.shrink();

        final hasWatchLinks =
            data.trailerUrl != null || data.streamingLinks.isNotEmpty;
        final hasRelations = data.relations.isNotEmpty;
        final hasRecs = data.recommendations.isNotEmpty;
        if (!hasWatchLinks && !hasRelations && !hasRecs) {
          return const SizedBox.shrink();
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (hasWatchLinks) ...[
              _sectionTitle(
                widget.isManga ? 'Onde Ler & Links Oficiais' : 'Trailer & Onde Assistir',
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (data.trailerUrl != null)
                    FilledButton.icon(
                      onPressed: () => _launchExternal(data.trailerUrl!),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.rose,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: const Icon(Icons.play_circle_fill_rounded, size: 18),
                      label: const Text(
                        'Assistir Trailer',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ...data.streamingLinks.take(6).map((link) {
                    return OutlinedButton.icon(
                      onPressed: () => _launchExternal(link.url),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.textPrimary,
                        backgroundColor: AppColors.surface,
                        side: const BorderSide(color: AppColors.border),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: const Icon(
                        Icons.open_in_new_rounded,
                        size: 15,
                        color: AppColors.cyan,
                      ),
                      label: Text(
                        link.site,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 12.5,
                        ),
                      ),
                    );
                  }),
                ],
              ),
              const SizedBox(height: 22),
            ],
            if (hasRelations) ...[
              _sectionTitle('Ordem & Relações da Franquia'),
              const SizedBox(height: 12),
              SizedBox(
                height: 214,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  itemCount: data.relations.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 12),
                  itemBuilder: (context, index) {
                    final r = data.relations[index];
                    return _MiniWorkCard(
                      title: r.title,
                      coverUrl: r.coverUrl,
                      badge: r.relationLabel,
                      badgeColor: r.isManga ? AppColors.cyan : AppColors.accent,
                      score: r.score,
                      year: r.year,
                      onTap:
                          () => _openWork(
                            id: r.id,
                            isManga: r.isManga,
                            title: r.title,
                          ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 22),
            ],
            if (hasRecs) ...[
              _sectionTitle('Se você gostou, veja também'),
              const SizedBox(height: 12),
              SizedBox(
                height: 214,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  itemCount: data.recommendations.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 12),
                  itemBuilder: (context, index) {
                    final rec = data.recommendations[index];
                    return _MiniWorkCard(
                      title: rec.title,
                      coverUrl: rec.coverUrl,
                      badge: rec.isManga ? 'MANGÁ' : 'ANIME',
                      badgeColor:
                          rec.isManga ? AppColors.cyan : AppColors.accent,
                      score: rec.score,
                      year: rec.year,
                      onTap:
                          () => _openWork(
                            id: rec.id,
                            isManga: rec.isManga,
                            title: rec.title,
                          ),
                    );
                  },
                ),
              ),
            ],
          ],
        );
      },
    );
  }

  Widget _sectionTitle(String title) {
    return Row(
      children: [
        Container(
          height: 20,
          width: 4,
          decoration: BoxDecoration(
            color: AppColors.accent,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 10),
        Text(
          title,
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontSize: 17.5,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

class _MiniWorkCard extends StatelessWidget {
  final String title;
  final String coverUrl;
  final String badge;
  final Color badgeColor;
  final double score;
  final int? year;
  final VoidCallback onTap;

  const _MiniWorkCard({
    required this.title,
    required this.coverUrl,
    required this.badge,
    required this.badgeColor,
    required this.score,
    required this.year,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: 122,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.border),
                  boxShadow: AppColors.cardShadow,
                ),
                clipBehavior: Clip.antiAlias,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CachedNetworkImage(
                      imageUrl: coverUrl,
                      fit: BoxFit.cover,
                      placeholder:
                          (_, __) => Container(color: AppColors.surfaceLight),
                      errorWidget:
                          (_, __, ___) => Container(
                            color: AppColors.surfaceLight,
                            child: const Icon(
                              Icons.movie_rounded,
                              color: AppColors.textSecondary,
                            ),
                          ),
                    ),
                    Positioned(
                      top: 6,
                      left: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: badgeColor.withValues(alpha: 0.92),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          badge.toUpperCase(),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ),
                    if (score > 0)
                      Positioned(
                        bottom: 6,
                        right: 6,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.78),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.star_rounded,
                                size: 11,
                                color: AppColors.gold,
                              ),
                              const SizedBox(width: 2),
                              Text(
                                score.toStringAsFixed(1),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 12,
                fontWeight: FontWeight.w700,
                height: 1.2,
              ),
            ),
            if (year != null && year! > 0)
              Text(
                '$year',
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 10.5,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
