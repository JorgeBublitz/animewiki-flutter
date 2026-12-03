import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../models/anime/anime.dart';
import '../../colors/app_colors.dart';
import '../../api_service.dart';
import 'all_characters_screen_anime.dart';
import '../../widgets/cards_anime/anime_person_card.dart';
import '../../widgets/image_lightbox.dart';
import '../../widgets/library_action_bar.dart';
import '../../utils/app_page_route.dart';
import '../../models/anime/anime_person.dart';

class AnimeDetailScreen extends StatefulWidget {
  final Anime anime;
  const AnimeDetailScreen({super.key, required this.anime});

  @override
  State<AnimeDetailScreen> createState() => _AnimeDetailScreenState();
}

class _AnimeDetailScreenState extends State<AnimeDetailScreen> {
  bool _expandedDesc = false;
  late Future<List<AnimePerson>> _mainCharactersFuture;
  late Future<List<AnimePerson>> _allCharactersFuture;
  late Future<List<({String slug, String title, String artists})>> _themesFuture;

  @override
  void initState() {
    super.initState();
    final animeId = widget.anime.malId ?? 0;
    _mainCharactersFuture = ApiService.buscarPersonagens(animeId);
    _allCharactersFuture = ApiService.buscarTodosPersonagens(animeId);
    _themesFuture = ApiService.buscarTrilhasAnime(widget.anime.title);
  }

  @override
  Widget build(BuildContext context) {
    final anime = widget.anime;
    final imageUrl = anime.images.jpg.imageUrl;

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          _buildHeroAppBar(context, anime, imageUrl),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: LibraryActionBar(
                mediaId: anime.malId ?? anime.title.hashCode,
                mediaType: 'anime',
                title: anime.title,
                imageUrl: imageUrl,
                globalScore: anime.score,
                totalCount: anime.episodes,
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: _StatsStrip(anime: anime),
            ),
          ),
          if (anime.genres.isNotEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children:
                      anime.genres
                          .map((g) => _GenreChip(label: g.name))
                          .toList(),
                ),
              ),
            ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
              child: _buildDescription(anime),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: _buildThemesSection(),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
              child: _buildMainCharacters(),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
              child: _buildAllCharacters(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeroAppBar(
    BuildContext context,
    Anime anime,
    String imageUrl,
  ) {
    return SliverAppBar(
      expandedHeight: 330,
      pinned: true,
      stretch: true,
      backgroundColor: AppColors.bg,
      surfaceTintColor: Colors.transparent,
      leading: Padding(
        padding: const EdgeInsets.all(8),
        child: CircleAvatar(
          backgroundColor: AppColors.bg.withValues(alpha: 0.72),
          child: IconButton(
            icon: const Icon(
              Icons.arrow_back_rounded,
              color: Colors.white,
              size: 20,
            ),
            onPressed: () => Navigator.pop(context),
          ),
        ),
      ),
      actions: [
        Padding(
          padding: const EdgeInsets.all(8),
          child: CircleAvatar(
            backgroundColor: AppColors.bg.withValues(alpha: 0.72),
            child: IconButton(
              tooltip: 'Voltar para o início',
              icon: const Icon(
                Icons.home_rounded,
                color: Colors.white,
                size: 20,
              ),
              onPressed: () => AppNav.goHome(context),
            ),
          ),
        ),
      ],
      flexibleSpace: FlexibleSpaceBar(
        collapseMode: CollapseMode.parallax,
        background: Stack(
          fit: StackFit.expand,
          children: [
            if (imageUrl.isNotEmpty)
              ImageFiltered(
                imageFilter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                child: CachedNetworkImage(
                  imageUrl: imageUrl,
                  fit: BoxFit.cover,
                  color: Colors.black.withValues(alpha: 0.45),
                  colorBlendMode: BlendMode.darken,
                  errorWidget: (_, __, ___) => Container(color: AppColors.surface),
                ),
              )
            else
              Container(color: AppColors.surface),
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    AppColors.bg.withValues(alpha: 0.25),
                    AppColors.bg.withValues(alpha: 0.72),
                    AppColors.bg,
                  ],
                  stops: const [0.0, 0.65, 1.0],
                ),
              ),
            ),
            Positioned(
              left: 16,
              right: 16,
              bottom: 18,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  GestureDetector(
                    onTap: () {
                      if (imageUrl.isNotEmpty) {
                        openImageLightbox(
                          context,
                          imageUrl: imageUrl,
                          caption: anime.title,
                        );
                      }
                    },
                    child: Container(
                      width: 122,
                      height: 180,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.18),
                          width: 1.5,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.55),
                            blurRadius: 18,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          CachedNetworkImage(
                            imageUrl: imageUrl,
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
                            right: 6,
                            bottom: 6,
                            child: Container(
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.65),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Icon(
                                Icons.zoom_in_rounded,
                                color: Colors.white,
                                size: 14,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            if (anime.score > 0)
                              _HeroPill(
                                icon: Icons.star_rounded,
                                label: anime.score.toStringAsFixed(1),
                                color: AppColors.gold,
                              ),
                            if (anime.rank > 0)
                              _HeroPill(
                                icon: Icons.leaderboard_rounded,
                                label: '#${anime.rank}',
                                color: AppColors.accent,
                              ),
                            if (anime.airing)
                              const _HeroPill(
                                icon: Icons.circle,
                                label: 'NO AR',
                                color: AppColors.success,
                                iconSize: 8,
                              ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          anime.title,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                            height: 1.15,
                            letterSpacing: -0.3,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          [
                            _translateType(anime.type),
                            if (anime.year != null && anime.year! > 0)
                              '${anime.year}',
                            if (anime.episodes != null && anime.episodes! > 0)
                              '${anime.episodes} eps',
                          ].join(' • '),
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDescription(Anime anime) {
    final synopsis =
        (anime.synopsis != null && anime.synopsis!.trim().isNotEmpty)
            ? anime.synopsis!.trim()
            : 'Sinopse não disponível.';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionTitle('Sinopse'),
        const SizedBox(height: 12),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AnimatedCrossFade(
                firstChild: Text(
                  synopsis,
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 14,
                    height: 1.55,
                  ),
                ),
                secondChild: Text(
                  synopsis,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 14,
                    height: 1.55,
                  ),
                ),
                crossFadeState:
                    _expandedDesc
                        ? CrossFadeState.showSecond
                        : CrossFadeState.showFirst,
                duration: const Duration(milliseconds: 250),
              ),
              if (synopsis.length > 210) ...[
                const SizedBox(height: 6),
                InkWell(
                  onTap: () => setState(() => _expandedDesc = !_expandedDesc),
                  child: Text(
                    _expandedDesc ? 'Mostrar menos' : 'Ler sinopse completa',
                    style: const TextStyle(
                      color: AppColors.accentSoft,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildThemesSection() {
    return FutureBuilder<List<({String slug, String title, String artists})>>(
      future: _themesFuture,
      builder: (context, snapshot) {
        final themes = snapshot.data ?? const [];
        if (themes.isEmpty) return const SizedBox.shrink();
        final visible = themes.take(6).toList();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _SectionTitle('Aberturas & Encerramentos'),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                children:
                    visible.map((t) {
                      final isOp = t.slug.toUpperCase().startsWith('OP');
                      final badgeColor =
                          isOp ? AppColors.accent : AppColors.cyan;
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          children: [
                            Container(
                              width: 44,
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: badgeColor.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: badgeColor.withValues(alpha: 0.5),
                                ),
                              ),
                              child: Text(
                                t.slug.isNotEmpty ? t.slug : 'OST',
                                style: TextStyle(
                                  color: badgeColor,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    t.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: AppColors.textPrimary,
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  if (t.artists.isNotEmpty)
                                    Text(
                                      t.artists,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: AppColors.textSecondary,
                                        fontSize: 12,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            Icon(
                              Icons.music_note_rounded,
                              size: 16,
                              color: badgeColor.withValues(alpha: 0.8),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildMainCharacters() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const _SectionTitle('Personagens Principais'),
      const SizedBox(height: 12),
      SizedBox(
        height: 148,
        child: FutureBuilder<List<AnimePerson>>(
          future: _mainCharactersFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(
                child: CircularProgressIndicator(color: AppColors.accent),
              );
            }
            if (snapshot.hasError ||
                !snapshot.hasData ||
                snapshot.data!.isEmpty) {
              return const Center(
                child: Text(
                  'Nenhum personagem disponível.',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              );
            }

            final characters = snapshot.data!;
            final itemCount = characters.length > 10 ? 10 : characters.length;

            return ListView.separated(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              itemCount: itemCount,
              itemBuilder:
                  (context, index) => AnimePersonCard(
                    personAnime: characters[index],
                    compactMode: true,
                  ),
              separatorBuilder: (_, __) => const SizedBox(width: 12),
            );
          },
        ),
      ),
    ],
  );

  Widget _buildAllCharacters() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      FutureBuilder<List<AnimePerson>>(
        future: _allCharactersFuture,
        builder: (context, snapshot) {
          final characters = snapshot.data ?? const <AnimePerson>[];
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(child: _SectionTitle('Elenco Completo')),
                  if (characters.length > 8)
                    TextButton.icon(
                      onPressed:
                          () => _navigateToAllCharacters(context, characters),
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.accent,
                      ),
                      icon: const Text(
                        'Ver todos',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                      label: const Icon(Icons.chevron_right_rounded, size: 18),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 148,
                child:
                    snapshot.connectionState == ConnectionState.waiting
                        ? const Center(
                          child: CircularProgressIndicator(
                            color: AppColors.accent,
                          ),
                        )
                        : characters.isEmpty
                        ? const Center(
                          child: Text(
                            'Nenhum personagem disponível.',
                            style: TextStyle(color: AppColors.textSecondary),
                          ),
                        )
                        : ListView.separated(
                          scrollDirection: Axis.horizontal,
                          physics: const BouncingScrollPhysics(),
                          itemCount:
                              characters.length > 10 ? 10 : characters.length,
                          itemBuilder:
                              (context, index) => AnimePersonCard(
                                personAnime: characters[index],
                                compactMode: true,
                              ),
                          separatorBuilder: (_, __) => const SizedBox(width: 12),
                        ),
              ),
            ],
          );
        },
      ),
    ],
  );

  void _navigateToAllCharacters(
    BuildContext context,
    List<AnimePerson> personAnimes,
  ) {
    if (personAnimes.isEmpty) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AllCharactersScreenAnime(listaPersonagens: personAnimes),
      ),
    );
  }

  static String _translateType(String type) =>
      {
        'tv': 'Série TV',
        'movie': 'Filme',
        'ova': 'OVA',
        'ona': 'ONA',
        'special': 'Especial',
        'tv special': 'Especial de TV',
      }[type.toLowerCase()] ??
      (type.isEmpty ? 'Anime' : type);
}

class _StatsStrip extends StatelessWidget {
  final Anime anime;
  const _StatsStrip({required this.anime});

  @override
  Widget build(BuildContext context) {
    final items = [
      ('Episódios', anime.episodes?.toString() ?? 'N/A', Icons.tv_rounded),
      ('Temporada', _translateSeason(anime.season), Icons.wb_sunny_outlined),
      ('Status', _translateStatus(anime.status), Icons.bolt_rounded),
      (
        'Popularidade',
        anime.popularity > 0 ? '#${anime.popularity}' : 'N/A',
        Icons.trending_up_rounded,
      ),
    ];

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children:
            items.map((item) {
              return Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(item.$3, size: 16, color: AppColors.accentSoft),
                    const SizedBox(height: 5),
                    Text(
                      item.$2,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w800,
                        fontSize: 12.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      item.$1,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 10.5,
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
      ),
    );
  }

  String _translateSeason(String? season) =>
      {
        'winter': 'Inverno',
        'spring': 'Primavera',
        'summer': 'Verão',
        'fall': 'Outono',
      }[season?.toLowerCase()] ??
      (season?.isNotEmpty == true ? season! : 'N/A');

  String _translateStatus(String status) =>
      {
        'finished airing': 'Finalizado',
        'currently airing': 'Em exibição',
        'airing': 'Em exibição',
        'releasing': 'Em exibição',
        'finished': 'Finalizado',
        'not_yet_aired': 'Em breve',
        'not_yet_released': 'Em breve',
        'upcoming': 'Em breve',
      }[status.toLowerCase()] ??
      (status.isEmpty ? 'N/A' : status);
}

class _HeroPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final double iconSize;

  const _HeroPill({
    required this.icon,
    required this.label,
    required this.color,
    this.iconSize = 13,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.55)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: iconSize, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w800,
              fontSize: 11.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _GenreChip extends StatelessWidget {
  final String label;
  const _GenreChip({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.surfaceLight,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: AppColors.textPrimary,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String title;
  const _SectionTitle(this.title);

  @override
  Widget build(BuildContext context) {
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
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}
