import 'dart:async';
import 'package:app/models/anime/anime.dart';
import 'package:app/models/manga/manga.dart';
import 'package:flutter/material.dart';
import '../api_service.dart';
import '../colors/app_colors.dart';
import '../services/auth_service.dart';
import '../services/offline_cache_service.dart';
import '../services/user_library_service.dart';
import 'home_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  double _opacity = 0.0;
  bool _mostrarCarregando = false;
  bool _erroCarregamento = false;
  String _erroMensagem = 'Não foi possível carregar o catálogo.';
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..repeat(reverse: true);

    _pulseAnimation = Tween<double>(begin: 0.96, end: 1.04).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    _iniciarAnimacoes();
    _carregarDados();
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  void _iniciarAnimacoes() {
    Future.delayed(const Duration(milliseconds: 80), () {
      if (mounted) setState(() => _opacity = 1.0);
    });
    Future.delayed(const Duration(milliseconds: 900), () {
      if (mounted) setState(() => _mostrarCarregando = true);
    });
  }

  Future<void> _carregarDados() async {
    final offline = OfflineCacheService.instance;
    await Future.wait([
      offline.ensureInitialized(),
      AuthService.instance.ensureLoaded(),
    ]);
    await UserLibraryService.instance.ensureLoaded();

    if (offline.isOffline) {
      final cachedAnimes = await offline.loadAnimes();
      final cachedMangas = await offline.loadMangas();
      if (!mounted) return;
      if (cachedAnimes.isNotEmpty || cachedMangas.isNotEmpty) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder:
                (_) => HomeScreen(animes: cachedAnimes, mangas: cachedMangas),
          ),
        );
        return;
      }
      _mostrarErro(mensagem: 'Sem conexão e nenhum catálogo salvo offline.');
      return;
    }

    final animesFuture = ApiService.topAnimes()
        .timeout(const Duration(seconds: 15))
        .catchError((e) {
          debugPrint('Falha ao carregar animes: $e');
          return <Anime>[];
        });
    final mangasFuture = ApiService.topMangas()
        .timeout(const Duration(seconds: 15))
        .catchError((e) {
          debugPrint('Falha ao carregar mangás: $e');
          return <Manga>[];
        });

    try {
      var animes = await animesFuture;
      var mangas = await mangasFuture;

      if (animes.isNotEmpty) {
        unawaited(offline.saveAnimes(animes));
      } else {
        animes = await offline.loadAnimes();
      }
      if (mangas.isNotEmpty) {
        unawaited(offline.saveMangas(mangas));
      } else {
        mangas = await offline.loadMangas();
      }

      if (!mounted) return;

      if (animes.isEmpty && mangas.isEmpty) {
        _mostrarErro();
        return;
      }

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => HomeScreen(animes: animes, mangas: mangas),
        ),
      );
    } catch (e) {
      _mostrarErro(mensagem: 'Erro inesperado ao carregar catálogo.');
    }
  }

  void _mostrarErro({String mensagem = 'Não foi possível carregar o catálogo.'}) {
    if (mounted) {
      setState(() {
        _erroMensagem = mensagem;
        _erroCarregamento = true;
        _mostrarCarregando = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(0, -0.25),
            radius: 0.9,
            colors: [
              AppColors.accent.withValues(alpha: 0.16),
              AppColors.bg,
            ],
          ),
        ),
        child: Center(
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 700),
            opacity: _opacity,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedBuilder(
                    animation: _pulseAnimation,
                    builder: (context, child) {
                      return Transform.scale(
                        scale: _pulseAnimation.value,
                        child: child,
                      );
                    },
                    child: Container(
                      width: 112,
                      height: 112,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(28),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.accent.withValues(alpha: 0.35),
                            blurRadius: 32,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Image.asset(
                        'assets/images/icon.png',
                        fit: BoxFit.cover,
                        errorBuilder:
                            (_, __, ___) => Container(
                              color: AppColors.surface,
                              child: const Icon(
                                Icons.play_circle_filled_rounded,
                                color: AppColors.accent,
                                size: 64,
                              ),
                            ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  RichText(
                    text: const TextSpan(
                      style: TextStyle(
                        fontSize: 34,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.8,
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
                  const SizedBox(height: 6),
                  const Text(
                    'Animes · Mangás · Dubladores · Notícias',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                      letterSpacing: 0.4,
                    ),
                  ),
                  const SizedBox(height: 36),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 350),
                    child:
                        _erroCarregamento
                            ? _erroWidget()
                            : _mostrarCarregando
                            ? _loadingWidget()
                            : const SizedBox(key: ValueKey('vazio'), height: 48),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _loadingWidget() {
    return const Column(
      key: ValueKey('carregando'),
      children: [
        SizedBox(
          width: 28,
          height: 28,
          child: CircularProgressIndicator(
            strokeWidth: 2.8,
            valueColor: AlwaysStoppedAnimation<Color>(AppColors.accent),
          ),
        ),
        SizedBox(height: 14),
        Text(
          'Carregando catálogo...',
          style: TextStyle(
            color: AppColors.textSecondary,
            fontSize: 13,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _erroWidget() {
    return Container(
      key: const ValueKey('erro'),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.wifi_off_rounded,
            color: AppColors.accent,
            size: 36,
          ),
          const SizedBox(height: 10),
          Text(
            _erroMensagem,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: () {
              setState(() {
                _erroCarregamento = false;
                _mostrarCarregando = true;
              });
              _carregarDados();
            },
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text(
              'Tentar novamente',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.accent,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
