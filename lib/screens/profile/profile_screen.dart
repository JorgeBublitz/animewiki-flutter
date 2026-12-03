import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../api_service.dart';
import '../../colors/app_colors.dart';
import '../../services/auth_service.dart';
import '../../services/community_service.dart';
import '../../services/offline_cache_service.dart';
import '../../services/user_library_service.dart';
import '../../utils/app_page_route.dart';
import '../../widgets/wrapped_share_dialog.dart';
import '../anime/anime_detail_screen.dart';
import '../auth/auth_screen.dart';
import '../manga/manga_detail_screen.dart';
import 'privacy_about_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  WatchStatus? _selectedFilter;
  bool _syncingOffline = false;

  @override
  void initState() {
    super.initState();
    AuthService.instance.ensureLoaded();
    UserLibraryService.instance.ensureLoaded();
    OfflineCacheService.instance.ensureInitialized();
  }

  @override
  Widget build(BuildContext context) {
    final library = UserLibraryService.instance;
    final auth = AuthService.instance;
    final offline = OfflineCacheService.instance;

    return ListenableBuilder(
      listenable: Listenable.merge([library, auth, offline]),
      builder: (context, _) {
        final profile = library.profile;
        final favorites = library.favorites;
        final entries =
            _selectedFilter == null
                ? library.allEntries
                : library.byStatus(_selectedFilter!);
        final avgScore = library.averageUserScore;

        return CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                child: _buildProfileHeader(context, profile, auth),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: _buildAccountSecurityCard(context, auth),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                child: _buildStatsRow(library, avgScore),
              ),
            ),
            if (library.totalCount > 0)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                  child: _buildStatusDistributionBar(library),
                ),
              ),
            if (library.totalCount > 0)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
                  child: _buildWrappedStatsCard(library),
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
                child: _buildStatusFilterChips(library),
              ),
            ),
            if (entries.isEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 18),
                  child: _buildEmptyState(),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
                sliver: SliverList.separated(
                  itemCount: entries.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder:
                      (context, index) => _LibraryEntryTile(
                        entry: entries[index],
                        service: library,
                        onOpen: () => _openEntryDetail(context, entries[index]),
                      ),
                ),
              ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
                child: _buildImportAniListCard(context, library),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                child: _buildCompareFriendsCard(context, library),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                child: _buildOfflineCenterCard(context, offline),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 36),
                child: _buildPrivacyAboutTile(context),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildProfileHeader(
    BuildContext context,
    UserProfile profile,
    AuthService auth,
  ) {
    final user = auth.currentUser;
    final displayName = user?.name ?? profile.displayName;
    final handle = user?.handle ?? profile.handle;
    final avatarColors = [
      AppColors.accent,
      AppColors.cyan,
      AppColors.gold,
      AppColors.accentSoft,
      AppColors.success,
    ];
    final avatarColor =
        avatarColors[profile.avatarColorIndex % avatarColors.length];
    final initial =
        displayName.trim().isNotEmpty ? displayName.trim()[0].toUpperCase() : 'A';

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.surface,
            AppColors.surfaceLight.withValues(alpha: 0.92),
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
          Stack(
            children: [
              Container(
                width: 62,
                height: 62,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [avatarColor, AppColors.cyan.withValues(alpha: 0.8)],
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
              if (user != null)
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: Container(
                    width: 18,
                    height: 18,
                    decoration: BoxDecoration(
                      color: AppColors.success,
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.surface, width: 2.5),
                    ),
                    child: const Icon(
                      Icons.check,
                      size: 10,
                      color: Colors.white,
                    ),
                  ),
                ),
            ],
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
                        displayName,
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
                      tooltip: 'Editar bio e perfil',
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(
                        Icons.edit_rounded,
                        size: 18,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
                Row(
                  children: [
                    Text(
                      handle,
                      style: const TextStyle(
                        color: AppColors.accentSoft,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (user != null) ...[
                      const SizedBox(width: 8),
                      Text(
                        '• ${user.maskedEmail}',
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ],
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

  Widget _buildAccountSecurityCard(BuildContext context, AuthService auth) {
    final user = auth.currentUser;
    if (user == null) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.accent.withValues(alpha: 0.45)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.shield_outlined, color: AppColors.cyan, size: 18),
                SizedBox(width: 8),
                Text(
                  'Conta & Segurança',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            const Text(
              'Entre com Google ou e-mail para salvar suas listas, favoritos e notas na nuvem (Supabase) e sincronizar entre aparelhos.',
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12.5,
                height: 1.38,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder:
                              (_) => const AuthScreen(startInRegisterMode: false),
                        ),
                      );
                    },
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.accent,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: const Icon(Icons.login_rounded, size: 17),
                    label: const Text(
                      'Entrar',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder:
                              (_) => const AuthScreen(startInRegisterMode: true),
                        ),
                      );
                    },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.textPrimary,
                      side: const BorderSide(color: AppColors.border),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: const Icon(Icons.person_add_alt_1_rounded, size: 17),
                    label: const Text(
                      'Criar Conta',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.success.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: AppColors.success.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.verified_user_rounded,
              color: AppColors.success,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user.isGoogle
                      ? 'Conta Google Conectada'
                      : 'Conta Supabase Ativa',
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  UserLibraryService.instance.isSyncingCloud
                      ? 'Sincronizando com a nuvem...'
                      : 'Nuvem Supabase + RLS • Offline-First',
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 11.5,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Sincronizar com a nuvem',
            onPressed: () async {
              await UserLibraryService.instance.syncWithCloud();
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Lista sincronizada com o Supabase!'),
                  backgroundColor: AppColors.surfaceLight,
                ),
              );
            },
            icon: const Icon(
              Icons.cloud_sync_rounded,
              size: 19,
              color: AppColors.accentSoft,
            ),
          ),
          if (!user.isGoogle)
            IconButton(
              tooltip: 'Alterar senha',
              onPressed: () => _openChangePasswordDialog(context),
              icon: const Icon(
                Icons.key_rounded,
                size: 19,
                color: AppColors.cyan,
              ),
            ),
          IconButton(
            tooltip: 'Sair da conta',
            onPressed: () async {
              await auth.logout();
              await UserLibraryService.instance.reloadForCurrentUser();
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Você saiu da conta.'),
                  backgroundColor: AppColors.surfaceLight,
                ),
              );
            },
            icon: const Icon(
              Icons.logout_rounded,
              size: 19,
              color: AppColors.rose,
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
        AppColors.cyan,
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

  Widget _buildWrappedStatsCard(UserLibraryService service) {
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

    // Histograma das notas próprias (faixas 1..10)
    final buckets = List<int>.filled(10, 0);
    var maxBucket = 0;
    for (final e in entries) {
      if (e.userScore != null && e.userScore! > 0) {
        final idx = (e.userScore!.round() - 1).clamp(0, 9);
        buckets[idx]++;
        if (buckets[idx] > maxBucket) maxBucket = buckets[idx];
      }
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.surface,
            AppColors.accent.withValues(alpha: 0.1),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.accent.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.auto_graph_rounded, color: AppColors.cyan, size: 19),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'AniPulse Wrapped • Suas Estatísticas',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: () => showWrappedShareDialog(context, service),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.accentSoft,
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                ),
                icon: const Icon(Icons.share_rounded, size: 15),
                label: const Text(
                  'Compartilhar',
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _wrappedMetric(
                  icon: Icons.schedule_rounded,
                  value: timeLabel,
                  label: 'Tempo em animes ($totalEpisodes eps)',
                  color: AppColors.cyan,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _wrappedMetric(
                  icon: Icons.auto_stories_rounded,
                  value: '$totalChapters',
                  label: 'Capítulos lidos',
                  color: AppColors.accentSoft,
                ),
              ),
            ],
          ),
          if (maxBucket > 0) ...[
            const SizedBox(height: 14),
            const Text(
              'Distribuição das Suas Notas (1–10)',
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 68,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: List.generate(10, (i) {
                  final count = buckets[i];
                  final ratio = maxBucket == 0 ? 0.0 : count / maxBucket;
                  return Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2.5),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Container(
                            height: (44 * ratio).clamp(count > 0 ? 6.0 : 3.0, 44.0),
                            decoration: BoxDecoration(
                              gradient:
                                  count > 0
                                      ? const LinearGradient(
                                        begin: Alignment.bottomCenter,
                                        end: Alignment.topCenter,
                                        colors: [
                                          AppColors.accent,
                                          AppColors.cyan,
                                        ],
                                      )
                                      : null,
                              color: count > 0 ? null : AppColors.surfaceLight,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            '${i + 1}',
                            style: TextStyle(
                              color:
                                  count > 0
                                      ? AppColors.textPrimary
                                      : AppColors.textSecondary,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _wrappedMetric({
    required IconData icon,
    required String value,
    required String label,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: AppColors.bg.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(height: 6),
          Text(
            value,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 16,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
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
  }

  Widget _buildStatusDistributionBar(UserLibraryService service) {
    final segments =
        WatchStatus.values
            .map((s) => (status: s, count: service.byStatus(s).length))
            .where((e) => e.count > 0)
            .toList();
    if (segments.isEmpty) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Distribuição da Minha Lista',
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 13,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              height: 10,
              child: Row(
                children:
                    segments
                        .map(
                          (seg) => Expanded(
                            flex: seg.count,
                            child: Container(color: seg.status.color),
                          ),
                        )
                        .toList(),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 12,
            runSpacing: 6,
            children:
                segments
                    .map(
                      (seg) => Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: seg.status.color,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            '${seg.status.label()}: ${seg.count}',
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    )
                    .toList(),
          ),
        ],
      ),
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
      padding: const EdgeInsets.all(22),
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
            size: 36,
          ),
          SizedBox(height: 10),
          Text(
            'Sua lista ainda está vazia aqui',
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
          SizedBox(height: 6),
          Text(
            'Abra qualquer anime ou mangá e toque em "Minha Lista", "Avaliar" ou no coração para montar seu perfil!',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12.5,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildImportAniListCard(
    BuildContext context,
    UserLibraryService library,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.cyan.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.cyan.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.cloud_download_rounded,
              color: AppColors.cyan,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Importar Lista do AniList',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'Traga seus animes e mangás públicos do AniList em 1 clique.',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          FilledButton(
            onPressed: () => _openImportAniListDialog(context, library),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.cyan,
              foregroundColor: Colors.black,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: const Text(
              'Importar',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5),
            ),
          ),
        ],
      ),
    );
  }

  void _openImportAniListDialog(
    BuildContext context,
    UserLibraryService library,
  ) {
    final userCtrl = TextEditingController();
    bool importing = false;
    String? err;

    showDialog<void>(
      context: context,
      builder:
          (ctx) => StatefulBuilder(
            builder: (ctx, setDialogState) {
              return AlertDialog(
                backgroundColor: AppColors.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                title: const Text(
                  'Importar do AniList',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Digite seu nome de usuário público no AniList para importar animes, mangás, notas e progresso:',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12.5,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: userCtrl,
                      style: const TextStyle(color: AppColors.textPrimary),
                      decoration: const InputDecoration(
                        labelText: 'Usuário AniList',
                        hintText: 'Ex.: jorge',
                      ),
                    ),
                    if (err != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        err!,
                        style: const TextStyle(
                          color: AppColors.rose,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ],
                ),
                actions: [
                  TextButton(
                    onPressed: importing ? null : () => Navigator.pop(ctx),
                    child: const Text('Cancelar'),
                  ),
                  FilledButton(
                    onPressed:
                        importing
                            ? null
                            : () async {
                              if (userCtrl.text.trim().isEmpty) {
                                setDialogState(
                                  () => err = 'Digite o usuário do AniList.',
                                );
                                return;
                              }
                              setDialogState(() {
                                importing = true;
                                err = null;
                              });
                              final count = await library.importFromAniList(
                                userCtrl.text,
                              );
                              if (!ctx.mounted) return;
                              if (count == 0) {
                                setDialogState(() {
                                  importing = false;
                                  err =
                                      'Nenhuma lista pública encontrada para esse usuário.';
                                });
                              } else {
                                Navigator.pop(ctx);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      '$count obras importadas do AniList com sucesso!',
                                    ),
                                    backgroundColor: AppColors.surfaceLight,
                                  ),
                                );
                              }
                            },
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.cyan,
                      foregroundColor: Colors.black,
                    ),
                    child: Text(importing ? 'Importando...' : 'Importar'),
                  ),
                ],
              );
            },
          ),
    );
  }

  Widget _buildPrivacyAboutTile(BuildContext context) {
    return InkWell(
      onTap: () => AppNav.push(context, const PrivacyAboutScreen()),
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: const Row(
          children: [
            Icon(
              Icons.privacy_tip_outlined,
              color: AppColors.textSecondary,
              size: 20,
            ),
            SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Privacidade, Segurança & Sobre',
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    'LGPD, atribuições de API e versão v1.0.0',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: AppColors.textSecondary),
          ],
        ),
      ),
    );
  }

  Widget _buildCompareFriendsCard(
    BuildContext context,
    UserLibraryService library,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.accent.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.people_alt_rounded,
                color: AppColors.accentSoft,
                size: 20,
              ),
              SizedBox(width: 8),
              Text(
                'Comparar Afinidade com Amigos',
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Compartilhe o código da sua lista ou cole o de um amigo para calcular a % de afinidade e títulos em comum (funciona offline!).',
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final code = library.exportComparisonCode();
                    await Clipboard.setData(ClipboardData(text: code));
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Código do seu perfil copiado!'),
                        backgroundColor: AppColors.surfaceLight,
                      ),
                    );
                  },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.textPrimary,
                    side: const BorderSide(color: AppColors.border),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.copy_rounded, size: 16),
                  label: const Text(
                    'Meu Código',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => _openCompareDialog(context, library),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.accent,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.compare_arrows_rounded, size: 17),
                  label: const Text(
                    'Comparar',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildOfflineCenterCard(
    BuildContext context,
    OfflineCacheService offline,
  ) {
    final stats = offline.stats;
    final syncText =
        stats.lastSyncedAt != null
            ? '${stats.lastSyncedAt!.hour.toString().padLeft(2, '0')}:${stats.lastSyncedAt!.minute.toString().padLeft(2, '0')}'
            : 'Ainda não sincronizado';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color:
              offline.isOffline
                  ? AppColors.gold.withValues(alpha: 0.5)
                  : AppColors.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                offline.isOffline
                    ? Icons.cloud_off_rounded
                    : Icons.cloud_done_rounded,
                color: offline.isOffline ? AppColors.gold : AppColors.cyan,
                size: 20,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Central Offline & Cache',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: (offline.isOffline ? AppColors.gold : AppColors.success)
                      .withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  offline.isOffline ? 'OFFLINE' : 'ONLINE',
                  style: TextStyle(
                    color: offline.isOffline ? AppColors.gold : AppColors.success,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Cache automático: ${stats.animeCount} animes • ${stats.mangaCount} mangás • ${stats.newsCount} notícias • ${stats.cachedPagesCount} páginas visitadas (sync: $syncText).',
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Tudo que você visita fica salvo automaticamente para abrir sem internet. Alterações na sua lista sincronizam sozinhas quando a rede voltar.',
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 11.5,
              height: 1.38,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed:
                      _syncingOffline
                          ? null
                          : () async {
                            setState(() => _syncingOffline = true);
                            try {
                              final results = await Future.wait([
                                ApiService.topAnimes(),
                                ApiService.topMangas(),
                                ApiService.buscarNoticiasAnime(),
                              ]);
                              await offline.saveAnimes(results[0] as dynamic);
                              await offline.saveMangas(results[1] as dynamic);
                              await offline.saveNews(results[2] as dynamic);
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Catálogo salvo para acesso offline!',
                                  ),
                                  backgroundColor: AppColors.surfaceLight,
                                ),
                              );
                            } catch (_) {
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Sem conexão para atualizar o cache agora.',
                                  ),
                                  backgroundColor: AppColors.surfaceLight,
                                ),
                              );
                            } finally {
                              if (mounted) {
                                setState(() => _syncingOffline = false);
                              }
                            }
                          },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.cyan,
                    side: const BorderSide(color: AppColors.border),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon:
                      _syncingOffline
                          ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.cyan,
                            ),
                          )
                          : const Icon(Icons.download_for_offline_rounded, size: 17),
                  label: Text(
                    _syncingOffline ? 'Salvando...' : 'Atualizar Offline',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              IconButton(
                tooltip: 'Limpar cache offline',
                onPressed: () async {
                  await offline.clearCache();
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Cache offline limpo.'),
                      backgroundColor: AppColors.surfaceLight,
                    ),
                  );
                },
                style: IconButton.styleFrom(
                  backgroundColor: AppColors.surfaceLight,
                  foregroundColor: AppColors.textSecondary,
                ),
                icon: const Icon(Icons.delete_outline_rounded, size: 19),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _openCompareDialog(BuildContext context, UserLibraryService library) {
    final codeCtrl = TextEditingController();
    ProfileComparisonResult? result;
    String? err;

    showDialog<void>(
      context: context,
      builder:
          (ctx) => StatefulBuilder(
            builder: (ctx, setDialogState) {
              return AlertDialog(
                backgroundColor: AppColors.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                title: const Text(
                  'Comparar com Amigo',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                content: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextField(
                        controller: codeCtrl,
                        maxLines: 2,
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 12.5,
                        ),
                        decoration: const InputDecoration(
                          hintText:
                              'Digite o @usuário do amigo ou cole o código offline...',
                        ),
                      ),
                      if (err != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          err!,
                          style: const TextStyle(
                            color: AppColors.rose,
                            fontSize: 12,
                          ),
                        ),
                      ],
                      if (result != null) ...[
                        const SizedBox(height: 14),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceLight,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${result!.affinityPercent}% de Afinidade com ${result!.friendName}',
                                style: const TextStyle(
                                  color: AppColors.cyan,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 14.5,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${result!.commonCount} títulos em comum${result!.commonTitles.isNotEmpty ? ': ${result!.commonTitles.take(4).join(', ')}' : ''}',
                                style: const TextStyle(
                                  color: AppColors.textSecondary,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('Fechar'),
                  ),
                  FilledButton(
                    onPressed: () async {
                      final input = codeCtrl.text.trim();
                      if (input.isEmpty) {
                        setDialogState(
                          () => err = 'Digite um @usuário ou cole um código.',
                        );
                        return;
                      }
                      if (input.startsWith('@') || input.length <= 28) {
                        final cloudRes = await CommunityService.compareByHandle(
                          input,
                        );
                        if (!ctx.mounted) return;
                        if (cloudRes.result != null) {
                          setDialogState(() {
                            err = null;
                            result = cloudRes.result;
                          });
                          return;
                        }
                        // Se não achou na nuvem, tenta interpretar como código offline
                        final offlineRes = library.compareWithCode(input);
                        setDialogState(() {
                          if (offlineRes != null) {
                            err = null;
                            result = offlineRes;
                          } else {
                            err = cloudRes.error ?? 'Usuário ou código inválido.';
                            result = null;
                          }
                        });
                        return;
                      }
                      final parsed = library.compareWithCode(input);
                      setDialogState(() {
                        if (parsed == null) {
                          err = 'Código inválido. Verifique e tente novamente.';
                          result = null;
                        } else {
                          err = null;
                          result = parsed;
                        }
                      });
                    },
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.accent,
                    ),
                    child: const Text('Calcular'),
                  ),
                ],
              );
            },
          ),
    );
  }

  void _openChangePasswordDialog(BuildContext context) {
    final currentCtrl = TextEditingController();
    final newCtrl = TextEditingController();
    String? err;

    showDialog<void>(
      context: context,
      builder:
          (ctx) => StatefulBuilder(
            builder: (ctx, setDialogState) {
              return AlertDialog(
                backgroundColor: AppColors.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                title: const Text(
                  'Alterar Senha',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: currentCtrl,
                      obscureText: true,
                      style: const TextStyle(color: AppColors.textPrimary),
                      decoration: const InputDecoration(
                        labelText: 'Senha atual',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: newCtrl,
                      obscureText: true,
                      style: const TextStyle(color: AppColors.textPrimary),
                      decoration: const InputDecoration(
                        labelText: 'Nova senha (mín. 8 chars, Aa1)',
                      ),
                    ),
                    if (err != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        err!,
                        style: const TextStyle(
                          color: AppColors.rose,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ],
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('Cancelar'),
                  ),
                  FilledButton(
                    onPressed: () async {
                      final res = await AuthService.instance.changePassword(
                        currentPassword: currentCtrl.text,
                        newPassword: newCtrl.text,
                      );
                      if (!ctx.mounted) return;
                      if (res.ok) {
                        Navigator.pop(ctx);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Senha atualizada com segurança!'),
                            backgroundColor: AppColors.surfaceLight,
                          ),
                        );
                      } else {
                        setDialogState(() => err = res.error);
                      }
                    },
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.accent,
                    ),
                    child: const Text('Atualizar'),
                  ),
                ],
              );
            },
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
