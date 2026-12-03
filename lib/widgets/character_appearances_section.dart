import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../api_service.dart';
import '../colors/app_colors.dart';
import '../screens/anime/anime_detail_screen.dart';
import '../screens/manga/manga_detail_screen.dart';
import '../utils/app_page_route.dart';

class CharacterAppearancesSection extends StatefulWidget {
  final int characterId;
  const CharacterAppearancesSection({super.key, required this.characterId});

  @override
  State<CharacterAppearancesSection> createState() =>
      _CharacterAppearancesSectionState();
}

class _CharacterAppearancesSectionState
    extends State<CharacterAppearancesSection> {
  late Future<
    List<
      ({
        int id,
        bool isManga,
        String title,
        String coverUrl,
        double score,
        int? year,
        String role,
      })
    >
  >
  _worksFuture;
  bool _opening = false;

  @override
  void initState() {
    super.initState();
    _worksFuture = ApiService.buscarObrasPersonagem(widget.characterId);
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
        final manga = await ApiService.buscarMangaPorId(id);
        if (!mounted) return;
        if (manga != null) {
          AppNav.push(context, MangaDetailScreen(manga: manga));
        }
      } else {
        final anime = await ApiService.buscarAnimePorId(id);
        if (!mounted) return;
        if (anime != null) {
          AppNav.push(context, AnimeDetailScreen(anime: anime));
        }
      }
    } finally {
      _opening = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder(
      future: _worksFuture,
      builder: (context, snapshot) {
        final works = snapshot.data ?? const [];
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const SizedBox(
            height: 150,
            child: Center(
              child: CircularProgressIndicator(color: AppColors.accent),
            ),
          );
        }
        if (works.isEmpty) return const SizedBox.shrink();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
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
                const Expanded(
                  child: Text(
                    'Animes & Mangás em que Aparece',
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 17.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Text(
                  '${works.length}',
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 214,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                itemCount: works.length,
                separatorBuilder: (_, __) => const SizedBox(width: 12),
                itemBuilder: (context, index) {
                  final w = works[index];
                  final badgeColor =
                      w.isManga ? AppColors.cyan : AppColors.accent;
                  return GestureDetector(
                    onTap:
                        () => _openWork(
                          id: w.id,
                          isManga: w.isManga,
                          title: w.title,
                        ),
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
                                    imageUrl: w.coverUrl,
                                    fit: BoxFit.cover,
                                    placeholder:
                                        (_, __) => Container(
                                          color: AppColors.surfaceLight,
                                        ),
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
                                        w.isManga ? 'MANGÁ' : 'ANIME',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 9.5,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                    ),
                                  ),
                                  if (w.score > 0)
                                    Positioned(
                                      bottom: 6,
                                      right: 6,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.black.withValues(
                                            alpha: 0.78,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            6,
                                          ),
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
                                              w.score.toStringAsFixed(1),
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
                            w.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              height: 1.2,
                            ),
                          ),
                          if (w.year != null && w.year! > 0)
                            Text(
                              '${w.year}',
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 10.5,
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}
