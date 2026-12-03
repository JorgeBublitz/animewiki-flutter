import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../models/anime/anime_person.dart';
import '../../colors/app_colors.dart';
import '../../widgets/voice_card.dart';
import '../../widgets/image_lightbox.dart';
import '../../widgets/character_appearances_section.dart';
import '../../utils/app_page_route.dart';
import 'package:app/models/dublagem/voice.dart';
import '../../api_service.dart';
import '../../models/character.dart';

class AnimePersonDetailScreen extends StatefulWidget {
  final AnimePerson animePerson;

  const AnimePersonDetailScreen({super.key, required this.animePerson});

  @override
  State<AnimePersonDetailScreen> createState() =>
      _AnimePersonDetailScreenState();
}

class _AnimePersonDetailScreenState extends State<AnimePersonDetailScreen> {
  bool _expandedDesc = false;
  bool _isLoading = true;
  Character? _characterDetails;
  String _errorMessage = '';
  late Future<List<Voice>> _voiceActorsFuture;
  late Future<List<({String title, String imageUrl})>> _galleryFuture;

  @override
  void initState() {
    super.initState();
    final charId = widget.animePerson.character.malId;
    final detalhesCompletos = ApiService.detalhesPersonagemComVozes(charId);
    _voiceActorsFuture = detalhesCompletos.then((r) => r.$2);
    _galleryFuture = ApiService.buscarGaleriaPersonagem(charId);
    _carregarDetalhesPersonagem(
      detalhesCompletos: detalhesCompletos,
      initial: true,
    );
  }

  Future<void> _carregarDetalhesPersonagem({
    Future<(Character, List<Voice>)>? detalhesCompletos,
    bool initial = false,
  }) async {
    try {
      final charId = widget.animePerson.character.malId;
      final future =
          detalhesCompletos ?? ApiService.detalhesPersonagemComVozes(charId);
      if (!initial && mounted) {
        setState(() {
          _isLoading = true;
          _errorMessage = '';
          _voiceActorsFuture = future.then((r) => r.$2);
          _galleryFuture = ApiService.buscarGaleriaPersonagem(charId);
        });
      }

      final (detalhes, _) = await future;
      if (!mounted) return;
      setState(() {
        _characterDetails = detalhes;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Erro ao carregar detalhes: $e';
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final person = widget.animePerson;
    final portraitUrl = person.character.images.jpg.imageUrl;

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          _buildHeroAppBar(context, person, portraitUrl),
          if (_isLoading)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: CircularProgressIndicator(color: AppColors.accent),
              ),
            )
          else if (_errorMessage.isNotEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.error_outline_rounded,
                        color: AppColors.accent,
                        size: 48,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        _errorMessage,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: AppColors.textSecondary),
                      ),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: () => _carregarDetalhesPersonagem(),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.accent,
                        ),
                        child: const Text('Tentar novamente'),
                      ),
                    ],
                  ),
                ),
              ),
            )
          else ...[
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: CharacterAppearancesSection(
                  characterId: widget.animePerson.character.malId,
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: _buildGallerySection(context),
              ),
            ),
            if (_characterDetails?.nicknames != null &&
                _characterDetails!.nicknames!.isNotEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: _buildNicknames(),
                ),
              ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: _buildDescription(),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 36),
                child: _buildVoicedCharacters(),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildHeroAppBar(
    BuildContext context,
    AnimePerson person,
    String portraitUrl,
  ) {
    final favorites = _characterDetails?.favorite ?? person.favorites;

    return SliverAppBar(
      expandedHeight: 315,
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
            if (portraitUrl.isNotEmpty)
              ImageFiltered(
                imageFilter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                child: CachedNetworkImage(
                  imageUrl: portraitUrl,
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
                      if (portraitUrl.isNotEmpty) {
                        openImageLightbox(
                          context,
                          imageUrl: portraitUrl,
                          caption: person.character.name,
                        );
                      }
                    },
                    child: Container(
                      width: 118,
                      height: 174,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.2),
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
                            imageUrl: portraitUrl,
                            fit: BoxFit.cover,
                            placeholder:
                                (_, __) => Container(color: AppColors.surfaceLight),
                            errorWidget:
                                (_, __, ___) => Container(
                                  color: AppColors.surfaceLight,
                                  child: const Icon(
                                    Icons.person_rounded,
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
                            _InfoPill(
                              icon: Icons.badge_rounded,
                              label: _translateRole(person.role),
                              color: AppColors.accent,
                            ),
                            if (favorites > 0)
                              _InfoPill(
                                icon: Icons.favorite_rounded,
                                label: _formatNumber(favorites),
                                color: AppColors.gold,
                              ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          person.character.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 23,
                            fontWeight: FontWeight.w900,
                            height: 1.15,
                          ),
                        ),
                        if (_characterDetails?.kanjiName != null &&
                            _characterDetails!.kanjiName!.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            _characterDetails!.kanjiName!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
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

  Widget _buildGallerySection(BuildContext context) {
    return FutureBuilder<List<({String title, String imageUrl})>>(
      future: _galleryFuture,
      builder: (context, snapshot) {
        final images = snapshot.data ?? const [];
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const SizedBox(
            height: 120,
            child: Center(
              child: CircularProgressIndicator(color: AppColors.accent),
            ),
          );
        }
        if (images.isEmpty) return const SizedBox.shrink();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(child: _SectionTitle('Galeria & Aparições')),
                Text(
                  '${images.length} imagens',
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 148,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                itemCount: images.length,
                separatorBuilder: (_, __) => const SizedBox(width: 12),
                itemBuilder: (context, index) {
                  final item = images[index];
                  return GestureDetector(
                    onTap:
                        () => openImageLightbox(
                          context,
                          imageUrl: item.imageUrl,
                          caption: item.title,
                        ),
                    child: Container(
                      width: index == 0 ? 112 : 184,
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.border),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          CachedNetworkImage(
                            imageUrl: item.imageUrl,
                            fit: BoxFit.cover,
                            placeholder:
                                (_, __) =>
                                    Container(color: AppColors.surfaceLight),
                            errorWidget:
                                (_, __, ___) =>
                                    Container(color: AppColors.surfaceLight),
                          ),
                          Positioned.fill(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    Colors.transparent,
                                    Colors.black.withValues(alpha: 0.78),
                                  ],
                                  stops: const [0.55, 1.0],
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            left: 8,
                            right: 8,
                            bottom: 8,
                            child: Text(
                              item.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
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

  Widget _buildNicknames() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const _SectionTitle('Apelidos'),
      const SizedBox(height: 10),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children:
            _characterDetails!.nicknames!.map((nickname) {
              return Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: AppColors.gold.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: AppColors.gold.withValues(alpha: 0.5),
                  ),
                ),
                child: Text(
                  nickname,
                  style: const TextStyle(
                    color: AppColors.gold,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              );
            }).toList(),
      ),
    ],
  );

  Widget _buildDescription() {
    final bio =
        (_characterDetails?.bio != null &&
                _characterDetails!.bio!.trim().isNotEmpty)
            ? _characterDetails!.bio!.trim()
            : 'Biografia indisponível.';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionTitle('Biografia'),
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
                  bio,
                  maxLines: 5,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 14,
                    height: 1.55,
                  ),
                ),
                secondChild: Text(
                  bio,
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
              if (bio.length > 230) ...[
                const SizedBox(height: 8),
                InkWell(
                  onTap: () => setState(() => _expandedDesc = !_expandedDesc),
                  child: Text(
                    _expandedDesc ? 'Mostrar menos' : 'Ler biografia completa',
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

  Widget _buildVoicedCharacters() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const _SectionTitle('Vozes & Dublagem'),
      const SizedBox(height: 12),
      SizedBox(
        height: 176,
        child: FutureBuilder<List<Voice>>(
          future: _voiceActorsFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(
                child: CircularProgressIndicator(color: AppColors.accent),
              );
            }
            if (snapshot.hasError ||
                !snapshot.hasData ||
                snapshot.data!.isEmpty) {
              return Container(
                width: double.infinity,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.border),
                ),
                child: const Text(
                  'Nenhum dublador listado para este personagem.',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              );
            }

            return ListView.separated(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              itemCount: snapshot.data!.length,
              itemBuilder:
                  (context, index) => VoiceCard(voice: snapshot.data![index]),
              separatorBuilder: (_, __) => const SizedBox(width: 12),
            );
          },
        ),
      ),
    ],
  );

  static String _translateRole(String role) =>
      {
        'main': 'Principal',
        'supporting': 'Coadjuvante',
        'background': 'Secundário',
      }[role.toLowerCase()] ??
      (role.isEmpty ? 'Personagem' : role);

  static String _formatNumber(int value) {
    if (value >= 1000) {
      return '${(value / 1000).toStringAsFixed(1)}k';
    }
    return value.toString();
  }
}

class _InfoPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _InfoPill({
    required this.icon,
    required this.label,
    required this.color,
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
          Icon(icon, size: 13, color: color),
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
