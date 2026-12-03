import 'dart:async';
import 'package:app/screens/anime/all_anime_screen.dart';
import 'package:app/screens/manga/all_manga_screen.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../api_service.dart';
import '../colors/app_colors.dart';
import '../models/anime/anime.dart';
import '../models/anime_news.dart';
import '../models/manga/manga.dart';
import '../screens/anime/anime_detail_screen.dart';
import '../screens/manga/manga_detail_screen.dart';
import '../screens/profile/profile_screen.dart';
import '../services/auth_service.dart';
import '../services/offline_cache_service.dart';
import '../services/user_library_service.dart';
import '../widgets/cards_anime/anime_card.dart';
import '../widgets/cards_manga/manga_card.dart';
import '../widgets/feature_carousel.dart';

class HomeScreen extends StatefulWidget {
  final List<Anime> animes;
  final List<Manga> mangas;

  const HomeScreen({super.key, required this.animes, required this.mangas});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedNav = 0; // 0: Animes, 1: Mangás, 2: Explorar, 3: Notícias

  late List<Anime> _sourceAnimes;
  late List<Manga> _sourceMangas;
  List<Anime> _filteredAnimes = const [];
  List<Manga> _filteredMangas = const [];
  List<Anime> _featuredAnimes = const [];
  List<Anime> _topAnimes = const [];
  List<Manga> _topMangas = const [];

  bool _isAdultContentEnabled = false;
  bool _isLoading = true;
  late Future<List<AnimeNews>> _newsFuture;
  late Future<List<({int episode, DateTime airingAt, Anime anime})>>
  _scheduleFuture;

  // Estado da aba Explorar (busca unificada Animes / Mangás + filtros avançados)
  bool _exploreIsAnime = true;
  final TextEditingController _exploreSearchCtrl = TextEditingController();
  Timer? _exploreDebounce;
  bool _exploreLoading = false;
  String _exploreQuery = '';
  List<Anime> _exploreAnimes = const [];
  List<Manga> _exploreMangas = const [];
  bool _exploreInitialized = false;
  String? _filterGenre;
  String? _filterSeason;
  int? _filterYear;
  String? _filterStatus;
  String? _filterFormat;
  String _filterSort = 'SCORE_DESC';

  int get _activeExploreFilterCount {
    var c = 0;
    if (_filterGenre != null) c++;
    if (_exploreIsAnime && _filterSeason != null) c++;
    if (_filterYear != null) c++;
    if (_filterStatus != null) c++;
    if (_filterFormat != null) c++;
    if (_filterSort != 'SCORE_DESC') c++;
    return c;
  }

  // Estado da aba Notícias (busca + filtro por portal)
  final TextEditingController _newsSearchCtrl = TextEditingController();
  String _newsQuery = '';
  String _selectedNewsSource = 'Todas';

  // Filtros rápidos por gênero na Home (Animes e Mangás)
  String _selectedAnimeGenre = 'Todos';
  String _selectedMangaGenre = 'Todos';

  // Controladores de rolagem para "voltar ao topo" ao tocar na aba ativa
  final ScrollController _animeScrollCtrl = ScrollController();
  final ScrollController _mangaScrollCtrl = ScrollController();

  @override
  void initState() {
    super.initState();
    _sourceAnimes = List<Anime>.from(widget.animes);
    _sourceMangas = List<Manga>.from(widget.mangas);
    _newsFuture = _loadNewsOfflineFirst();
    _scheduleFuture = ApiService.buscarProximosEpisodios(limit: 10);
    OfflineCacheService.instance.ensureInitialized();
    AuthService.instance.ensureLoaded();
    UserLibraryService.instance.ensureLoaded();
    if (_sourceAnimes.isNotEmpty) {
      OfflineCacheService.instance.saveAnimes(_sourceAnimes);
    }
    if (_sourceMangas.isNotEmpty) {
      OfflineCacheService.instance.saveMangas(_sourceMangas);
    }
    _bootstrap();
  }

  Future<List<AnimeNews>> _loadNewsOfflineFirst() async {
    final offline = OfflineCacheService.instance;
    if (offline.isOffline) {
      return offline.loadNews();
    }
    final live = await ApiService.buscarNoticiasAnime();
    if (live.isNotEmpty) {
      unawaited(offline.saveNews(live));
      return live;
    }
    return offline.loadNews();
  }

  @override
  void dispose() {
    _exploreDebounce?.cancel();
    _exploreSearchCtrl.dispose();
    _newsSearchCtrl.dispose();
    _animeScrollCtrl.dispose();
    _mangaScrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _bootstrap() async {
    await _loadPreferences();
    await _initializeData();
  }

  Future<void> _loadPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _isAdultContentEnabled = prefs.getBool('adultContentEnabled') ?? false;
    });
  }

  int _comparePositiveAsc(int a, int b) {
    final normA = a > 0 ? a : 999999999;
    final normB = b > 0 ? b : 999999999;
    return normA.compareTo(normB);
  }

  Future<void> _initializeData() async {
    if (!mounted) return;
    setState(() => _isLoading = true);

    try {
      _filteredAnimes = _filterContent(_sourceAnimes);
      _filteredMangas = _filterContent(_sourceMangas);

      final sortedAnimesByPopularity = List<Anime>.from(_filteredAnimes)
        ..sort((a, b) => _comparePositiveAsc(a.popularity, b.popularity));
      _featuredAnimes = sortedAnimesByPopularity.take(5).toList();

      final sortedAnimesByRank = List<Anime>.from(_filteredAnimes)
        ..sort((a, b) => _comparePositiveAsc(a.rank, b.rank));
      _topAnimes = sortedAnimesByRank.take(10).toList();

      final sortedMangasByRank = List<Manga>.from(_filteredMangas)
        ..sort((a, b) => _comparePositiveAsc(a.rank, b.rank));
      _topMangas = sortedMangasByRank.take(10).toList();
    } catch (e) {
      debugPrint('Erro ao inicializar dados: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _refreshCatalog() async {
    try {
      final results = await Future.wait([
        ApiService.topAnimes().catchError((_) => _sourceAnimes),
        ApiService.topMangas().catchError((_) => _sourceMangas),
      ]);
      if (!mounted) return;
      _sourceAnimes = results[0] as List<Anime>;
      _sourceMangas = results[1] as List<Manga>;
      await _initializeData();
    } catch (_) {}
  }

  Future<void> _runExploreSearch({String? query}) async {
    final q = (query ?? _exploreQuery).trim();
    if (!mounted) return;
    setState(() {
      _exploreQuery = q;
      _exploreLoading = true;
      _exploreInitialized = true;
    });
    try {
      if (_activeExploreFilterCount > 0) {
        final res = await ApiService.buscarCatalogoFiltrado(
          isAnime: _exploreIsAnime,
          query: q,
          genre: _filterGenre,
          season: _filterSeason,
          year: _filterYear,
          status: _filterStatus,
          format: _filterFormat,
          sort: _filterSort,
          limit: 24,
        );
        if (mounted) {
          setState(() {
            if (_exploreIsAnime) {
              _exploreAnimes = res.animes;
            } else {
              _exploreMangas = res.mangas;
            }
          });
        }
      } else if (_exploreIsAnime) {
        final res = await ApiService.fetchAnimes(page: 1, limit: 20, query: q);
        if (mounted) {
          setState(() => _exploreAnimes = res['animes'] as List<Anime>);
        }
      } else {
        final res = await ApiService.fetchMangas(page: 1, limit: 20, query: q);
        if (mounted) {
          setState(() => _exploreMangas = res['mangas'] as List<Manga>);
        }
      }
    } catch (_) {
      // mantém estado atual em erro transitório
    } finally {
      if (mounted) setState(() => _exploreLoading = false);
    }
  }

  void _openAdvancedFiltersSheet() {
    String? genre = _filterGenre;
    String? season = _filterSeason;
    int? year = _filterYear;
    String? status = _filterStatus;
    String? format = _filterFormat;
    String sort = _filterSort;

    const genres = [
      ('Action', 'Ação'),
      ('Adventure', 'Aventura'),
      ('Comedy', 'Comédia'),
      ('Drama', 'Drama'),
      ('Fantasy', 'Fantasia'),
      ('Mystery', 'Mistério'),
      ('Romance', 'Romance'),
      ('Sci-Fi', 'Sci-Fi'),
      ('Slice of Life', 'Slice of Life'),
      ('Sports', 'Esportes'),
      ('Supernatural', 'Sobrenatural'),
      ('Thriller', 'Suspense'),
    ];
    const seasons = [
      ('WINTER', 'Inverno'),
      ('SPRING', 'Primavera'),
      ('SUMMER', 'Verão'),
      ('FALL', 'Outono'),
    ];
    const years = [2026, 2025, 2024, 2023, 2022, 2020, 2015, 2010];
    final statuses =
        _exploreIsAnime
            ? const [
              ('RELEASING', 'Em exibição'),
              ('FINISHED', 'Finalizado'),
              ('NOT_YET_RELEASED', 'Em breve'),
            ]
            : const [
              ('RELEASING', 'Publicando'),
              ('FINISHED', 'Concluído'),
              ('HIATUS', 'Em hiato'),
            ];
    final formats =
        _exploreIsAnime
            ? const [
              ('TV', 'Série TV'),
              ('MOVIE', 'Filme'),
              ('OVA', 'OVA'),
              ('ONA', 'ONA'),
            ]
            : const [
              ('MANGA', 'Mangá'),
              ('NOVEL', 'Light Novel'),
              ('ONE_SHOT', 'One-shot'),
            ];
    const sorts = [
      ('SCORE_DESC', 'Melhor Nota'),
      ('POPULARITY_DESC', 'Mais Populares'),
      ('TRENDING_DESC', 'Em Alta Agora'),
      ('START_DATE_DESC', 'Mais Recentes'),
    ];

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder:
          (ctx) => StatefulBuilder(
            builder: (ctx, setSheetState) {
              Widget chipGroup<T>({
                required String title,
                required List<(T, String)> items,
                required T? current,
                required ValueChanged<T?> onPick,
              }) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children:
                          items.map((item) {
                            final selected = current == item.$1;
                            return ChoiceChip(
                              selected: selected,
                              onSelected:
                                  (_) => setSheetState(
                                    () => onPick(selected ? null : item.$1),
                                  ),
                              label: Text(item.$2),
                              selectedColor: AppColors.accent,
                              backgroundColor: AppColors.surfaceLight,
                              labelStyle: TextStyle(
                                color:
                                    selected
                                        ? Colors.white
                                        : AppColors.textPrimary,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                              side: BorderSide(
                                color:
                                    selected
                                        ? AppColors.accent
                                        : AppColors.border,
                              ),
                            );
                          }).toList(),
                    ),
                    const SizedBox(height: 16),
                  ],
                );
              }

              return DraggableScrollableSheet(
                expand: false,
                initialChildSize: 0.78,
                maxChildSize: 0.92,
                builder:
                    (_, scrollCtrl) => Padding(
                      padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
                      child: Column(
                        children: [
                          Container(
                            width: 40,
                            height: 4,
                            decoration: BoxDecoration(
                              color: AppColors.border,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              const Expanded(
                                child: Text(
                                  'Filtros Avançados',
                                  style: TextStyle(
                                    color: AppColors.textPrimary,
                                    fontSize: 18,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                              TextButton(
                                onPressed: () {
                                  setSheetState(() {
                                    genre = null;
                                    season = null;
                                    year = null;
                                    status = null;
                                    format = null;
                                    sort = 'SCORE_DESC';
                                  });
                                },
                                child: const Text(
                                  'Limpar tudo',
                                  style: TextStyle(color: AppColors.cyan),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Expanded(
                            child: ListView(
                              controller: scrollCtrl,
                              children: [
                                chipGroup<String>(
                                  title: 'Ordenar por',
                                  items: sorts,
                                  current: sort,
                                  onPick: (v) => sort = v ?? 'SCORE_DESC',
                                ),
                                chipGroup<String>(
                                  title: 'Gênero',
                                  items: genres,
                                  current: genre,
                                  onPick: (v) => genre = v,
                                ),
                                if (_exploreIsAnime)
                                  chipGroup<String>(
                                    title: 'Temporada',
                                    items: seasons,
                                    current: season,
                                    onPick: (v) => season = v,
                                  ),
                                chipGroup<int>(
                                  title: 'Ano',
                                  items: years.map((y) => (y, '$y')).toList(),
                                  current: year,
                                  onPick: (v) => year = v,
                                ),
                                chipGroup<String>(
                                  title: 'Status',
                                  items: statuses,
                                  current: status,
                                  onPick: (v) => status = v,
                                ),
                                chipGroup<String>(
                                  title: 'Formato',
                                  items: formats,
                                  current: format,
                                  onPick: (v) => format = v,
                                ),
                              ],
                            ),
                          ),
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton(
                              onPressed: () {
                                Navigator.pop(ctx);
                                setState(() {
                                  _filterGenre = genre;
                                  _filterSeason = season;
                                  _filterYear = year;
                                  _filterStatus = status;
                                  _filterFormat = format;
                                  _filterSort = sort;
                                });
                                _runExploreSearch();
                              },
                              style: FilledButton.styleFrom(
                                backgroundColor: AppColors.accent,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              child: const Text(
                                'Aplicar Filtros',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14.5,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
              );
            },
          ),
    );
  }

  List<T> _filterContent<T>(List<T> items) {
    if (_isAdultContentEnabled) return items;
    if (T == Anime) {
      return items
          .where(
            (item) =>
                (item as Anime).rating != 'R+ - Mild Nudity' &&
                (item as Anime).rating != 'Rx - Hentai',
          )
          .toList();
    }
    return items;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: _buildAppBar(),
      body:
          _isLoading
              ? const Center(
                child: CircularProgressIndicator(color: AppColors.accent),
              )
              : Column(
                children: [
                  ListenableBuilder(
                    listenable: OfflineCacheService.instance,
                    builder: (context, _) {
                      final offline = OfflineCacheService.instance;
                      if (!offline.isOffline) return const SizedBox.shrink();
                      return Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.gold.withValues(alpha: 0.14),
                          border: const Border(
                            bottom: BorderSide(color: AppColors.border),
                          ),
                        ),
                        child: const Row(
                          children: [
                            Icon(
                              Icons.cloud_off_rounded,
                              size: 16,
                              color: AppColors.gold,
                            ),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Sem internet • Usando cache offline automático',
                                style: TextStyle(
                                  color: AppColors.gold,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                  Expanded(
                    child: IndexedStack(
                      index: _selectedNav,
                      children: [
                        _buildAnimeTab(),
                        _buildMangaTab(),
                        _buildExploreTab(),
                        _buildNewsTab(),
                        const ProfileScreen(),
                      ],
                    ),
                  ),
                ],
              ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: AppColors.border, width: 1)),
        ),
        child: NavigationBar(
          selectedIndex: _selectedNav,
          height: 66,
          onDestinationSelected: (index) {
            if (index == _selectedNav) {
              if (index == 0 && _animeScrollCtrl.hasClients) {
                _animeScrollCtrl.animateTo(
                  0,
                  duration: const Duration(milliseconds: 350),
                  curve: Curves.easeOutCubic,
                );
              } else if (index == 1 && _mangaScrollCtrl.hasClients) {
                _mangaScrollCtrl.animateTo(
                  0,
                  duration: const Duration(milliseconds: 350),
                  curve: Curves.easeOutCubic,
                );
              }
              return;
            }
            setState(() => _selectedNav = index);
            if (index == 2 && !_exploreInitialized) {
              _runExploreSearch(query: '');
            }
          },
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.play_circle_outline_rounded),
              selectedIcon: Icon(Icons.play_circle_rounded),
              label: 'Animes',
            ),
            NavigationDestination(
              icon: Icon(Icons.menu_book_outlined),
              selectedIcon: Icon(Icons.menu_book_rounded),
              label: 'Mangás',
            ),
            NavigationDestination(
              icon: Icon(Icons.search_rounded),
              selectedIcon: Icon(Icons.manage_search_rounded),
              label: 'Explorar',
            ),
            NavigationDestination(
              icon: Icon(Icons.newspaper_outlined),
              selectedIcon: Icon(Icons.newspaper_rounded),
              label: 'Notícias',
            ),
            NavigationDestination(
              icon: Icon(Icons.person_outline_rounded),
              selectedIcon: Icon(Icons.person_rounded),
              label: 'Perfil',
            ),
          ],
        ),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: AppColors.bg,
      elevation: 0,
      centerTitle: false,
      titleSpacing: 16,
      title: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(9),
              color: AppColors.surface,
            ),
            clipBehavior: Clip.antiAlias,
            child: Image.asset(
              'assets/images/icon.png',
              fit: BoxFit.cover,
              errorBuilder:
                  (_, __, ___) => const Icon(
                    Icons.play_circle_filled_rounded,
                    color: AppColors.accent,
                    size: 24,
                  ),
            ),
          ),
          const SizedBox(width: 10),
          RichText(
            text: const TextSpan(
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.4,
              ),
              children: [
                TextSpan(
                  text: 'Ani',
                  style: TextStyle(color: AppColors.textPrimary),
                ),
                TextSpan(
                  text: 'Pulse',
                  style: TextStyle(color: AppColors.accent),
                ),
              ],
            ),
          ),
        ],
      ),
      actions: [
        IconButton(
          tooltip: 'Explorar catálogo',
          icon: const Icon(Icons.search_rounded, color: AppColors.textPrimary),
          onPressed: () {
            setState(() => _selectedNav = 2);
            if (!_exploreInitialized) _runExploreSearch(query: '');
          },
        ),
        ListenableBuilder(
          listenable: Listenable.merge([
            AuthService.instance,
            UserLibraryService.instance,
          ]),
          builder: (context, _) {
            final user = AuthService.instance.currentUser;
            final name =
                user?.name ?? UserLibraryService.instance.profile.displayName;
            final initial =
                name.trim().isNotEmpty ? name.trim()[0].toUpperCase() : 'A';
            return Padding(
              padding: const EdgeInsets.only(right: 12, left: 4),
              child: GestureDetector(
                onTap: () => setState(() => _selectedNav = 4),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [AppColors.accent, AppColors.cyan],
                        ),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        initial,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                          fontSize: 13.5,
                        ),
                      ),
                    ),
                    if (user != null)
                      Positioned(
                        right: -2,
                        bottom: -2,
                        child: Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: AppColors.success,
                            shape: BoxShape.circle,
                            border: Border.all(color: AppColors.bg, width: 1.5),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildQuickSearchBanner() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () {
          setState(() => _selectedNav = 2);
          if (!_exploreInitialized) _runExploreSearch(query: '');
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border),
          ),
          child: const Row(
            children: [
              Icon(Icons.search_rounded, color: AppColors.accent, size: 20),
              SizedBox(width: 10),
              Text(
                'Buscar animes, mangás, personagens...',
                style: TextStyle(color: AppColors.textSecondary, fontSize: 13.5),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static const Map<String, String> _genreQueryMap = {
    'Todos': '',
    'Ação': 'action',
    'Fantasia': 'fantasy',
    'Aventura': 'adventure',
    'Drama': 'drama',
    'Comédia': 'comedy',
    'Sci-Fi': 'sci-fi',
    'Romance': 'romance',
    'Mistério': 'mystery',
  };

  Widget _buildGenreStrip({
    required List<String> genres,
    required String selected,
    required ValueChanged<String> onSelect,
  }) {
    return SizedBox(
      height: 36,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: genres.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final label = genres[index];
          final active = label == selected;
          return GestureDetector(
            onTap: () => onSelect(label),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 170),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              decoration: BoxDecoration(
                color: active ? AppColors.accent : AppColors.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: active ? AppColors.accent : AppColors.border,
                ),
              ),
              child: Text(
                label,
                style: TextStyle(
                  color: active ? Colors.white : AppColors.textSecondary,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  String _formatCountdown(DateTime target) {
    final diff = target.difference(DateTime.now());
    if (diff.isNegative) return 'Saiu agora';
    if (diff.inDays > 0) {
      return 'em ${diff.inDays}d ${diff.inHours % 24}h';
    }
    if (diff.inHours > 0) {
      return 'em ${diff.inHours}h ${diff.inMinutes % 60}m';
    }
    return 'em ${diff.inMinutes.clamp(1, 59)}m';
  }

  Widget _buildScheduleSection() {
    return FutureBuilder<List<({int episode, DateTime airingAt, Anime anime})>>(
      future: _scheduleFuture,
      builder: (context, snapshot) {
        final items = snapshot.data ?? const [];
        if (items.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionHeader('Calendário • Próximos Episódios'),
            const SizedBox(height: 12),
            SizedBox(
              height: 102,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: items.length,
                separatorBuilder: (_, __) => const SizedBox(width: 12),
                itemBuilder: (context, index) {
                  final item = items[index];
                  final inMyList =
                      UserLibraryService.instance.getEntry(
                        'anime',
                        item.anime.malId ?? 0,
                      ) !=
                      null;
                  return GestureDetector(
                    onTap:
                        () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => AnimeDetailScreen(anime: item.anime),
                          ),
                        ),
                    child: Container(
                      width: 246,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color:
                              inMyList
                                  ? AppColors.accent.withValues(alpha: 0.7)
                                  : AppColors.border,
                        ),
                      ),
                      child: Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Image.network(
                              item.anime.images.jpg.imageUrl,
                              width: 56,
                              height: 80,
                              fit: BoxFit.cover,
                              errorBuilder:
                                  (_, __, ___) => Container(
                                    width: 56,
                                    height: 80,
                                    color: AppColors.surfaceLight,
                                  ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Wrap(
                                  spacing: 5,
                                  runSpacing: 4,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 7,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.cyan.withValues(
                                          alpha: 0.16,
                                        ),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        'Ep ${item.episode} • ${_formatCountdown(item.airingAt)}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: AppColors.cyan,
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                    if (inMyList)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: AppColors.accent.withValues(
                                            alpha: 0.22,
                                          ),
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: const Text(
                                          'NA LISTA',
                                          style: TextStyle(
                                            color: AppColors.accentSoft,
                                            fontSize: 9.5,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  item.anime.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: AppColors.textPrimary,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                    height: 1.2,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 24),
          ],
        );
      },
    );
  }

  Widget _buildContinueWatchingSection() {
    final service = UserLibraryService.instance;
    return ListenableBuilder(
      listenable: service,
      builder: (context, _) {
        final watching = service.byStatus(WatchStatus.watching);
        if (watching.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionHeader(
              'Continuar da Sua Lista',
              actionLabel: 'Perfil',
              onAction: () => setState(() => _selectedNav = 4),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 92,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: watching.length,
                separatorBuilder: (_, __) => const SizedBox(width: 12),
                itemBuilder: (context, index) {
                  final entry = watching[index];
                  final unit = entry.isManga ? 'cap' : 'ep';
                  final progressLabel =
                      entry.totalCount != null && entry.totalCount! > 0
                          ? '${entry.progress}/${entry.totalCount} $unit'
                          : '${entry.progress} $unit';
                  return Container(
                    width: 248,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Image.network(
                            entry.imageUrl,
                            width: 50,
                            height: 70,
                            fit: BoxFit.cover,
                            errorBuilder:
                                (_, __, ___) => Container(
                                  width: 50,
                                  height: 70,
                                  color: AppColors.surfaceLight,
                                ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                entry.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: AppColors.textPrimary,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13.5,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                progressLabel,
                                style: const TextStyle(
                                  color: AppColors.cyan,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: '+1 progresso',
                          onPressed:
                              () => service.incrementProgress(
                                entry.mediaType,
                                entry.id,
                              ),
                          style: IconButton.styleFrom(
                            backgroundColor: AppColors.accent.withValues(
                              alpha: 0.18,
                            ),
                            foregroundColor: AppColors.accentSoft,
                          ),
                          icon: const Icon(Icons.plus_one_rounded, size: 18),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 22),
          ],
        );
      },
    );
  }

  Widget _buildAnimeTab() {
    final genreKey = _genreQueryMap[_selectedAnimeGenre] ?? '';
    final showcaseAnimes =
        genreKey.isEmpty
            ? _filteredAnimes.take(12).toList()
            : _filteredAnimes
                .where(
                  (a) => a.genres.any(
                    (g) => g.name.toLowerCase().contains(genreKey),
                  ),
                )
                .take(12)
                .toList();

    final seasonal =
        _filteredAnimes
            .where(
              (anime) =>
                  anime.airing ||
                  anime.status.toLowerCase() == 'currently airing' ||
                  anime.status.toLowerCase() == 'releasing',
            )
            .take(10)
            .toList();

    return RefreshIndicator(
      onRefresh: _refreshCatalog,
      color: AppColors.accent,
      child: SingleChildScrollView(
        controller: _animeScrollCtrl,
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        padding: const EdgeInsets.only(bottom: 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildQuickSearchBanner(),
            if (_featuredAnimes.isNotEmpty) ...[
              FeatureCarousel(animes: _featuredAnimes),
              const SizedBox(height: 22),
            ],
            _buildContinueWatchingSection(),
            _buildScheduleSection(),
            _buildGenreStrip(
              genres: const [
                'Todos',
                'Ação',
                'Fantasia',
                'Aventura',
                'Drama',
                'Comédia',
                'Sci-Fi',
                'Romance',
              ],
              selected: _selectedAnimeGenre,
              onSelect: (g) => setState(() => _selectedAnimeGenre = g),
            ),
            const SizedBox(height: 18),
            _sectionHeader(
              _selectedAnimeGenre == 'Todos'
                  ? 'Em Alta no Catálogo'
                  : 'Animes de $_selectedAnimeGenre',
              actionLabel: 'Explorar tudo',
              onAction:
                  () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => AllAnimeScreen(initialAnimes: _topAnimes),
                    ),
                  ),
            ),
            const SizedBox(height: 14),
            if (showcaseAnimes.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16, vertical: 20),
                child: Text(
                  'Nenhum anime deste gênero carregado ainda. Use Explorar para buscar mais.',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              )
            else
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 190,
                  crossAxisSpacing: 14,
                  mainAxisSpacing: 16,
                  childAspectRatio: 0.58,
                ),
                itemCount: showcaseAnimes.length,
                itemBuilder: (context, index) {
                  final anime = showcaseAnimes[index];
                  return GestureDetector(
                    onTap:
                        () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => AnimeDetailScreen(anime: anime),
                          ),
                        ),
                    child: AnimeCard(anime: anime, showRank: false),
                  );
                },
              ),
            if (seasonal.isNotEmpty) ...[
              const SizedBox(height: 26),
              _sectionHeader('Em Exibição na Temporada'),
              const SizedBox(height: 12),
              _buildHorizontalList(seasonal, isAnime: true),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildMangaTab() {
    final genreKey = _genreQueryMap[_selectedMangaGenre] ?? '';
    final showcaseMangas =
        genreKey.isEmpty
            ? _filteredMangas.take(12).toList()
            : _filteredMangas
                .where(
                  (m) => m.genres.any(
                    (g) => g.name.toLowerCase().contains(genreKey),
                  ),
                )
                .take(12)
                .toList();

    final publishing =
        _filteredMangas.where((manga) => manga.publishing).take(10).toList();

    return RefreshIndicator(
      onRefresh: _refreshCatalog,
      color: AppColors.accent,
      child: SingleChildScrollView(
        controller: _mangaScrollCtrl,
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        padding: const EdgeInsets.only(top: 10, bottom: 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildGenreStrip(
              genres: const [
                'Todos',
                'Ação',
                'Fantasia',
                'Aventura',
                'Drama',
                'Mistério',
                'Romance',
              ],
              selected: _selectedMangaGenre,
              onSelect: (g) => setState(() => _selectedMangaGenre = g),
            ),
            const SizedBox(height: 18),
            _sectionHeader(
              _selectedMangaGenre == 'Todos'
                  ? 'Destaques em Mangá'
                  : 'Mangás de $_selectedMangaGenre',
              actionLabel: 'Explorar tudo',
              onAction:
                  () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder:
                          (_) => AllMangaScreen(initialMangas: _topMangas),
                    ),
                  ),
            ),
            const SizedBox(height: 14),
            if (showcaseMangas.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16, vertical: 20),
                child: Text(
                  'Nenhum mangá deste gênero carregado ainda. Use Explorar para buscar mais.',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              )
            else
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 190,
                  crossAxisSpacing: 14,
                  mainAxisSpacing: 16,
                  childAspectRatio: 0.58,
                ),
                itemCount: showcaseMangas.length,
                itemBuilder: (context, index) {
                  final manga = showcaseMangas[index];
                  return GestureDetector(
                    onTap:
                        () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => MangaDetailScreen(manga: manga),
                          ),
                        ),
                    child: MangaCard(manga: manga, showRank: false),
                  );
                },
              ),
            if (publishing.isNotEmpty) ...[
              const SizedBox(height: 26),
              _sectionHeader('Em Publicação Agora'),
              const SizedBox(height: 12),
              _buildHorizontalList(publishing, isAnime: false),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildExploreTab() {
    final itemsCount =
        _exploreIsAnime ? _exploreAnimes.length : _exploreMangas.length;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
          child: Column(
            children: [
              // Toggle Animes / Mangás
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: [
                    _segmentButton(
                      label: 'Animes',
                      selected: _exploreIsAnime,
                      onTap: () {
                        if (!_exploreIsAnime) {
                          setState(() => _exploreIsAnime = true);
                          _runExploreSearch();
                        }
                      },
                    ),
                    _segmentButton(
                      label: 'Mangás',
                      selected: !_exploreIsAnime,
                      onTap: () {
                        if (_exploreIsAnime) {
                          setState(() => _exploreIsAnime = false);
                          _runExploreSearch();
                        }
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Container(
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.28),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: TextField(
                  controller: _exploreSearchCtrl,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w500,
                  ),
                  decoration: InputDecoration(
                    hintText:
                        _exploreIsAnime
                            ? 'Buscar anime, gênero ou título...'
                            : 'Buscar mangá, manhwa ou autor...',
                    hintStyle: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 13.5,
                    ),
                    filled: true,
                    fillColor: AppColors.surface,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    prefixIcon: Container(
                      margin: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppColors.accent.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.search_rounded,
                        color: AppColors.accent,
                        size: 20,
                      ),
                    ),
                    suffixIcon: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_exploreSearchCtrl.text.isNotEmpty)
                          IconButton(
                            icon: const Icon(
                              Icons.close_rounded,
                              color: AppColors.textSecondary,
                            ),
                            onPressed: () {
                              _exploreDebounce?.cancel();
                              _exploreSearchCtrl.clear();
                              _runExploreSearch(query: '');
                            },
                          ),
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: InkWell(
                            onTap: _openAdvancedFiltersSheet,
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                color:
                                    _activeExploreFilterCount > 0
                                        ? AppColors.accent
                                        : AppColors.surfaceLight,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color:
                                      _activeExploreFilterCount > 0
                                          ? AppColors.accent
                                          : AppColors.border,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.tune_rounded,
                                    size: 16,
                                    color:
                                        _activeExploreFilterCount > 0
                                            ? Colors.white
                                            : AppColors.cyan,
                                  ),
                                  if (_activeExploreFilterCount > 0) ...[
                                    const SizedBox(width: 4),
                                    Text(
                                      '$_activeExploreFilterCount',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: const BorderSide(color: AppColors.border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: const BorderSide(
                        color: AppColors.accent,
                        width: 1.5,
                      ),
                    ),
                  ),
                  onChanged: (value) {
                    setState(() {});
                    _exploreDebounce?.cancel();
                    _exploreDebounce = Timer(
                      const Duration(milliseconds: 420),
                      () => _runExploreSearch(query: value),
                    );
                  },
                  onSubmitted: (value) {
                    _exploreDebounce?.cancel();
                    _runExploreSearch(query: value);
                  },
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 34,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  children:
                      (_exploreIsAnime
                              ? const [
                                'Frieren',
                                'Solo Leveling',
                                'One Piece',
                                'Jujutsu Kaisen',
                                'Attack on Titan',
                                'Dandadan',
                              ]
                              : const [
                                'Berserk',
                                'Vagabond',
                                'One Piece',
                                'Chainsaw Man',
                                'Vinland Saga',
                                'Monster',
                              ])
                          .map((term) {
                            final isCurrent =
                                _exploreQuery.toLowerCase() ==
                                term.toLowerCase();
                            return Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: GestureDetector(
                                onTap: () {
                                  _exploreDebounce?.cancel();
                                  _exploreSearchCtrl.text = term;
                                  _runExploreSearch(query: term);
                                },
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 160),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color:
                                        isCurrent
                                            ? AppColors.accent
                                            : AppColors.surfaceLight,
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(
                                      color:
                                          isCurrent
                                              ? AppColors.accent
                                              : AppColors.border,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.local_fire_department_rounded,
                                        size: 13,
                                        color:
                                            isCurrent
                                                ? Colors.white
                                                : AppColors.gold,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        term,
                                        style: TextStyle(
                                          color:
                                              isCurrent
                                                  ? Colors.white
                                                  : AppColors.textPrimary,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          })
                          .toList(),
                ),
              ),
              if (!_exploreLoading && itemsCount > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Row(
                    children: [
                      Text(
                        _exploreQuery.isEmpty
                            ? 'Em alta agora ($itemsCount)'
                            : '$itemsCount resultados para "$_exploreQuery"',
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child:
              _exploreLoading
                  ? const Center(
                    child: CircularProgressIndicator(color: AppColors.accent),
                  )
                  : itemsCount == 0
                  ? const Center(
                    child: Text(
                      'Nenhum título encontrado.',
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                  )
                  : GridView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                    gridDelegate:
                        const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 195,
                          crossAxisSpacing: 14,
                          mainAxisSpacing: 16,
                          childAspectRatio: 0.58,
                        ),
                    itemCount: itemsCount,
                    itemBuilder: (context, index) {
                      if (_exploreIsAnime) {
                        final anime = _exploreAnimes[index];
                        return GestureDetector(
                          onTap:
                              () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder:
                                      (_) => AnimeDetailScreen(anime: anime),
                                ),
                              ),
                          child: AnimeCard(anime: anime, showRank: false),
                        );
                      }
                      final manga = _exploreMangas[index];
                      return GestureDetector(
                        onTap:
                            () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => MangaDetailScreen(manga: manga),
                              ),
                            ),
                        child: MangaCard(manga: manga, showRank: false),
                      );
                    },
                  ),
        ),
      ],
    );
  }

  Widget _segmentButton({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            color: selected ? AppColors.accent : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              color: selected ? Colors.white : AppColors.textSecondary,
              fontWeight: FontWeight.w700,
              fontSize: 13.5,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNewsTab() {
    return RefreshIndicator(
      color: AppColors.accent,
      onRefresh: () async {
        final refreshed = ApiService.buscarNoticiasAnime();
        setState(() => _newsFuture = refreshed);
        await refreshed;
      },
      child: FutureBuilder<List<AnimeNews>>(
        future: _newsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: AppColors.accent),
            );
          }
          final allNews = snapshot.data ?? const <AnimeNews>[];
          if (allNews.isEmpty) {
            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(32),
              children: const [
                SizedBox(height: 80),
                Icon(
                  Icons.newspaper_rounded,
                  color: AppColors.textSecondary,
                  size: 48,
                ),
                SizedBox(height: 12),
                Text(
                  'Nenhuma notícia disponível no momento.\nPuxe para atualizar.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 14,
                  ),
                ),
              ],
            );
          }

          final sources = <String>{'Todas', ...allNews.map((n) => n.source)}.toList();
          final queryLower = _newsQuery.trim().toLowerCase();
          final newsList =
              allNews.where((item) {
                final matchesSource =
                    _selectedNewsSource == 'Todas' ||
                    item.source == _selectedNewsSource;
                final matchesQuery =
                    queryLower.isEmpty ||
                    item.title.toLowerCase().contains(queryLower) ||
                    item.summary.toLowerCase().contains(queryLower) ||
                    item.source.toLowerCase().contains(queryLower);
                return matchesSource && matchesQuery;
              }).toList();

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                child: Column(
                  children: [
                    TextField(
                      controller: _newsSearchCtrl,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 14,
                      ),
                      decoration: InputDecoration(
                        hintText: 'Pesquisar notícias de anime e mangá...',
                        hintStyle: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 13.5,
                        ),
                        filled: true,
                        fillColor: AppColors.surface,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        prefixIcon: const Icon(
                          Icons.search_rounded,
                          color: AppColors.accent,
                          size: 20,
                        ),
                        suffixIcon:
                            _newsQuery.isNotEmpty
                                ? IconButton(
                                  icon: const Icon(
                                    Icons.close_rounded,
                                    color: AppColors.textSecondary,
                                  ),
                                  onPressed: () {
                                    _newsSearchCtrl.clear();
                                    setState(() => _newsQuery = '');
                                  },
                                )
                                : null,
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(color: AppColors.border),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(
                            color: AppColors.accent,
                            width: 1.5,
                          ),
                        ),
                      ),
                      onChanged: (v) => setState(() => _newsQuery = v),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 32,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: sources.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 8),
                        itemBuilder: (context, index) {
                          final src = sources[index];
                          final selected = _selectedNewsSource == src;
                          return GestureDetector(
                            onTap:
                                () => setState(() => _selectedNewsSource = src),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 160),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color:
                                    selected
                                        ? AppColors.accent
                                        : AppColors.surface,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color:
                                      selected
                                          ? AppColors.accent
                                          : AppColors.border,
                                ),
                              ),
                              child: Text(
                                src,
                                style: TextStyle(
                                  color:
                                      selected
                                          ? Colors.white
                                          : AppColors.textSecondary,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child:
                    newsList.isEmpty
                        ? const Center(
                          child: Text(
                            'Nenhuma notícia encontrada para essa busca.',
                            style: TextStyle(color: AppColors.textSecondary),
                          ),
                        )
                        : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
                          itemCount: newsList.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 14),
                          itemBuilder: (context, index) {
                            final item = newsList[index];
                            final isFeatured = index == 0 && _newsQuery.isEmpty;
                            return Container(
                              decoration: BoxDecoration(
                                color: AppColors.surface,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: AppColors.border),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (item.imageUrl.isNotEmpty)
                                    SizedBox(
                                      width: double.infinity,
                                      height: isFeatured ? 185 : 145,
                                      child: Image.network(
                                        item.imageUrl,
                                        fit: BoxFit.cover,
                                        errorBuilder:
                                            (_, __, ___) =>
                                                const SizedBox.shrink(),
                                      ),
                                    ),
                                  Padding(
                                    padding: const EdgeInsets.all(14),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 9,
                                                    vertical: 3,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: AppColors.accent
                                                    .withValues(alpha: 0.16),
                                                borderRadius:
                                                    BorderRadius.circular(20),
                                                border: Border.all(
                                                  color: AppColors.accent
                                                      .withValues(alpha: 0.5),
                                                ),
                                              ),
                                              child: Text(
                                                item.source,
                                                style: const TextStyle(
                                                  color: AppColors.accentSoft,
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ),
                                            if (isFeatured) ...[
                                              const SizedBox(width: 8),
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 8,
                                                      vertical: 3,
                                                    ),
                                                decoration: BoxDecoration(
                                                  color: AppColors.gold
                                                      .withValues(alpha: 0.16),
                                                  borderRadius:
                                                      BorderRadius.circular(20),
                                                ),
                                                child: const Text(
                                                  'DESTAQUE',
                                                  style: TextStyle(
                                                    color: AppColors.gold,
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.w800,
                                                  ),
                                                ),
                                              ),
                                            ],
                                            const Spacer(),
                                            if (item.publishedAt.isNotEmpty)
                                              Text(
                                                item.publishedAt
                                                    .split(' ')
                                                    .first,
                                                style: const TextStyle(
                                                  color:
                                                      AppColors.textSecondary,
                                                  fontSize: 11,
                                                ),
                                              ),
                                          ],
                                        ),
                                        const SizedBox(height: 10),
                                        Text(
                                          item.title,
                                          style: TextStyle(
                                            color: AppColors.textPrimary,
                                            fontSize: isFeatured ? 17.5 : 15.5,
                                            fontWeight: FontWeight.w800,
                                            height: 1.28,
                                          ),
                                        ),
                                        if (item.summary.isNotEmpty) ...[
                                          const SizedBox(height: 6),
                                          Text(
                                            item.summary,
                                            maxLines: isFeatured ? 4 : 3,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              color: AppColors.textSecondary,
                                              fontSize: 13,
                                              height: 1.45,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _sectionHeader(
    String title, {
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 20,
            decoration: BoxDecoration(
              color: AppColors.accent,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 10),
          Text(
            title,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
              letterSpacing: 0.2,
            ),
          ),
          const Spacer(),
          if (actionLabel != null && onAction != null)
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(
                foregroundColor: AppColors.accent,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    actionLabel,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 2),
                  const Icon(Icons.chevron_right_rounded, size: 18),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildHorizontalList(List<dynamic> items, {required bool isAnime}) {
    if (items.isEmpty) {
      return const SizedBox(
        height: 120,
        child: Center(
          child: Text(
            'Nenhum item disponível.',
            style: TextStyle(color: AppColors.textSecondary),
          ),
        ),
      );
    }

    return SizedBox(
      height: 268,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: items.length,
        itemBuilder: (context, index) {
          final item = items[index];
          return Padding(
            padding: const EdgeInsets.only(right: 14),
            child: SizedBox(
              width: 148,
              child:
                  isAnime
                      ? GestureDetector(
                        onTap:
                            () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => AnimeDetailScreen(anime: item),
                              ),
                            ),
                        child: AnimeCard(anime: item as Anime, showRank: false),
                      )
                      : GestureDetector(
                        onTap:
                            () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => MangaDetailScreen(manga: item),
                              ),
                            ),
                        child: MangaCard(manga: item as Manga, showRank: false),
                      ),
            ),
          );
        },
      ),
    );
  }
}
