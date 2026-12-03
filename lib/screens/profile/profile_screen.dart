import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../../api_service.dart';
import '../../colors/app_colors.dart';
import '../../services/user_library_service.dart';
import '../anime/anime_detail_screen.dart';
import '../manga/manga_detail_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  WatchStatus? _selectedFilter; // null = todos

  @override
  void initState() {
    super.initState();
    UserLibraryService.instance.ensureLoaded();
  }

  @override
  Widget build(BuildContext context) {
    final service = UserLibraryService.instance;
    return ListenableBuilder(
      listenable: service,
      builder: (context, _) {
        final profile = service.profile;
        final favorites = service.favorites;
        final entries =
            _selectedFilter == null
                ? service.allEntries
                : service.byStatus(_selectedFilter!);
        final avgScore = service.averageUserScore;

        return CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                child: _buildProfileHeader(context, profile),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
                child: _buildStatsRow(service, avgScore),
              ),
            ),
            if (favorites.isNotEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 18),
                  child: _buildFavoritesCarousel(favorites),
                ),
              ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: _buildStatusFilterChips(service),
              ),
            ),
            if (entries.isEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                  child: _buildEmptyState(),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                sliver: SliverList.separated(
                  itemCount: entries.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder:
                      (context, index) => _LibraryEntryTile(
                        entry: entries[index],
                        service: service,
                        onOpen: () => _openEntryDetail(context, entries[index]),
                      ),
                ),
              ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                child: _buildCloudRoadmapCard(),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildProfileHeader(BuildContext context, UserProfile profile) {
    final avatarColors = [
      AppColors.accent,
      const Color(0xFF38BDF8),
      AppColors.gold,
      const Color(0xFFA78BFA),
      AppColors.success,
    ];
    final avatarColor =
        avatarColors[profile.avatarColorIndex % avatarColors.length];
    final initial =
        profile.displayName.trim().isNotEmpty
            ? profile.displayName.trim()[0].toUpperCase()
            : 'A';

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.surface,
            AppColors.surfaceLight.withValues(alpha: 0.9),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [avatarColor, avatarColor.withValues(alpha: 0.65)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(18),
              boxShadow: [
                BoxShadow(
                  color: avatarColor.withValues(alpha: 0.35),
                  blurRadius: 14,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            alignment: Alignment.center,
            child: Text(
              initial,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 26,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        profile.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 19,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => _openEditProfileDialog(context, profile),
                      tooltip: 'Editar perfil',
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(
                        Icons.edit_rounded,
                        size: 18,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
                Text(
                  profile.handle,
                  style: const TextStyle(
                    color: AppColors.accentSoft,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  profile.bio,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12.5,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatsRow(UserLibraryService service, double? avgScore) {
    final cards = [
      ('Na Lista', '${service.totalCount}', Icons.bookmark_rounded, AppColors.accent),
      ('Assistindo', '${service.watchingCount}', Icons.play_circle_rounded, AppColors.success),
      ('Concluídos', '${service.completedCount}', Icons.check_circle_rounded, AppColors.gold),
      (
        'Nota Média',
        avgScore != null ? avgScore.toStringAsFixed(1) : '—',
        Icons.star_rounded,
        const Color(0xFF38BDF8),
      ),
    ];

    return Row(
      children:
          cards.map((c) {
            return Expanded(
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 4),
                padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  children: [
                    Icon(c.$3, size: 17, color: c.$4),
                    const SizedBox(height: 6),
                    Text(
                      c.$2,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      c.$1,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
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
          }).toList(),
    );
  }

  Future<void> _openEntryDetail(BuildContext context, LibraryEntry entry) async {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Abrindo detalhes...'),
        duration: Duration(milliseconds: 900),
        backgroundColor: AppColors.surfaceLight,
      ),
    );
    if (entry.isManga) {
      final manga = await ApiService.buscarMangaPorId(entry.id);
      if (!context.mounted) return;
      if (manga != null) {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => MangaDetailScreen(manga: manga)),
        );
      }
    } else {
      final anime = await ApiService.buscarAnimePorId(entry.id);
      if (!context.mounted) return;
      if (anime != null) {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => AnimeDetailScreen(anime: anime)),
        );
      }
    }
  }

  Widget _buildFavoritesCarousel(List<LibraryEntry> favorites) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Container(
                width: 4,
                height: 18,
                decoration: BoxDecoration(
                  color: AppColors.accent,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 10),
              const Text(
                'Meus Favoritos',
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.accent.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${favorites.length}',
                  style: const TextStyle(
                    color: AppColors.accentSoft,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 174,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: favorites.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final item = favorites[index];
              return GestureDetector(
                onTap: () => _openEntryDetail(context, item),
                child: SizedBox(
                  width: 108,
                  child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: AppColors.accent.withValues(alpha: 0.5),
                          ),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            CachedNetworkImage(
                              imageUrl: item.imageUrl,
                              fit: BoxFit.cover,
                              errorWidget:
                                  (_, __, ___) =>
                                      Container(color: AppColors.surfaceLight),
                            ),
                            if (item.userScore != null)
                              Positioned(
                                top: 6,
                                right: 6,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.78),
                                    borderRadius: BorderRadius.circular(8),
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
                                        item.userScore!.toStringAsFixed(1),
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
                      item.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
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
  }

  Widget _buildStatusFilterChips(UserLibraryService service) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        children: [
          _filterChip(
            label: 'Todos (${service.totalCount})',
            selected: _selectedFilter == null,
            onTap: () => setState(() => _selectedFilter = null),
          ),
          ...WatchStatus.values.map((s) {
            final count = service.byStatus(s).length;
            return Padding(
              padding: const EdgeInsets.only(left: 8),
              child: _filterChip(
                label: '${s.label()} ($count)',
                selected: _selectedFilter == s,
                color: s.color,
                onTap: () => setState(() => _selectedFilter = s),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _filterChip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
    Color color = AppColors.accent,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? color : AppColors.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: selected ? color : AppColors.border),
        ),
        child: Text(
          label,
          style: TextStyle(
            color:
                selected
                    ? (color == AppColors.gold ? Colors.black : Colors.white)
                    : AppColors.textSecondary,
            fontWeight: FontWeight.w700,
            fontSize: 12.5,
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: const Column(
        children: [
          Icon(
            Icons.auto_awesome_rounded,
            color: AppColors.accentSoft,
            size: 38,
          ),
          SizedBox(height: 10),
          Text(
            'Sua lista ainda está vazia aqui',
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 15.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          SizedBox(height: 6),
          Text(
            'Abra qualquer anime ou mangá e toque em "Minha Lista", "Avaliar" ou no coração ❤️ para montar seu perfil!',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCloudRoadmapCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.accent.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.accent.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.people_alt_rounded,
              color: AppColors.accentSoft,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Conta na Nuvem & Comparar Perfis',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 3),
                Text(
                  'Seus dados já ficam salvos no dispositivo. Em breve: Login, sincronização e % de afinidade com amigos!',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _openEditProfileDialog(BuildContext context, UserProfile profile) {
    final nameCtrl = TextEditingController(text: profile.displayName);
    final handleCtrl = TextEditingController(text: profile.handle);
    final bioCtrl = TextEditingController(text: profile.bio);

    showDialog<void>(
      context: context,
      builder:
          (ctx) => AlertDialog(
            backgroundColor: AppColors.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            title: const Text(
              'Editar Perfil',
              style: TextStyle(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w800,
              ),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameCtrl,
                    style: const TextStyle(color: AppColors.textPrimary),
                    decoration: const InputDecoration(labelText: 'Nome'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: handleCtrl,
                    style: const TextStyle(color: AppColors.textPrimary),
                    decoration: const InputDecoration(labelText: '@usuário'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: bioCtrl,
                    maxLines: 2,
                    style: const TextStyle(color: AppColors.textPrimary),
                    decoration: const InputDecoration(labelText: 'Bio'),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: () {
                  UserLibraryService.instance.updateProfile(
                    profile.copyWith(
                      displayName:
                          nameCtrl.text.trim().isEmpty
                              ? profile.displayName
                              : nameCtrl.text.trim(),
                      handle:
                          handleCtrl.text.trim().isEmpty
                              ? profile.handle
                              : handleCtrl.text.trim(),
                      bio: bioCtrl.text.trim(),
                    ),
                  );
                  Navigator.pop(ctx);
                },
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.accent,
                ),
                child: const Text('Salvar'),
              ),
            ],
          ),
    );
  }
}

class _LibraryEntryTile extends StatelessWidget {
  final LibraryEntry entry;
  final UserLibraryService service;
  final VoidCallback onOpen;

  const _LibraryEntryTile({
    required this.entry,
    required this.service,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    final unit = entry.isManga ? 'cap' : 'ep';
    final progressText =
        entry.totalCount != null && entry.totalCount! > 0
            ? '${entry.progress}/${entry.totalCount} $unit'
            : '${entry.progress} $unit';

    return InkWell(
      onTap: onOpen,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(11),
            child: CachedNetworkImage(
              imageUrl: entry.imageUrl,
              width: 56,
              height: 82,
              fit: BoxFit.cover,
              errorWidget:
                  (_, __, ___) => Container(
                    width: 56,
                    height: 82,
                    color: AppColors.surfaceLight,
                    child: const Icon(
                      Icons.movie_rounded,
                      color: AppColors.textSecondary,
                    ),
                  ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (entry.status != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: entry.status!.color.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          entry.status!.label(isManga: entry.isManga),
                          style: TextStyle(
                            color: entry.status!.color,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    const SizedBox(width: 6),
                    Text(
                      entry.isManga ? 'Mangá' : 'Anime',
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (entry.isFavorite) ...[
                      const SizedBox(width: 6),
                      const Icon(
                        Icons.favorite_rounded,
                        size: 13,
                        color: AppColors.accent,
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 5),
                Text(
                  entry.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 5),
                Row(
                  children: [
                    if (entry.userScore != null) ...[
                      const Icon(
                        Icons.star_rounded,
                        size: 14,
                        color: AppColors.gold,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        'Sua nota: ${entry.userScore!.toStringAsFixed(1)}',
                        style: const TextStyle(
                          color: AppColors.gold,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(width: 10),
                    ],
                    Text(
                      progressText,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: '+1 progresso',
            onPressed: () => service.incrementProgress(entry.mediaType, entry.id),
            style: IconButton.styleFrom(
              backgroundColor: AppColors.surfaceLight,
              foregroundColor: AppColors.accentSoft,
            ),
            icon: const Icon(Icons.plus_one_rounded, size: 19),
          ),
        ],
      ),
      ),
    );
  }
}
