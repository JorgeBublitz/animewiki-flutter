import 'package:flutter/material.dart';
import '../../colors/app_colors.dart';

/// Tela oficial de Política de Privacidade, Segurança & Atribuições (requisito Play Store).
class PrivacyAboutScreen extends StatelessWidget {
  const PrivacyAboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: AppColors.bg,
        elevation: 0,
        title: const Text(
          'Privacidade & Sobre o AniPulse',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w800,
            fontSize: 17.5,
          ),
        ),
      ),
      body: ListView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
        children: [
          _sectionCard(
            icon: Icons.verified_user_rounded,
            color: AppColors.success,
            title: 'Política de Privacidade & LGPD',
            body:
                'O AniPulse coleta apenas os dados estritamente necessários para sua conta (nome, @usuário, e-mail) e suas listas pessoais (status, progresso, favoritos e avaliações). Suas senhas são protegidas por criptografia no servidor (Supabase Auth) e todos os registros privados usam Row Level Security (RLS), garantindo que somente você possa alterar seus dados. Você pode sair ou solicitar a exclusão dos seus dados a qualquer momento.',
          ),
          const SizedBox(height: 14),
          _sectionCard(
            icon: Icons.movie_filter_rounded,
            color: AppColors.accentSoft,
            title: 'Conteúdo & Direitos Autorais',
            body:
                'O AniPulse é um catálogo informativo, tracker pessoal e comunidade de fãs. O aplicativo NÃO hospeda, reproduz nem distribui episódios piratas ou capítulos de mangá. Links de "Onde Assistir" redirecionam exclusivamente para plataformas oficiais licenciadas (como Crunchyroll, Netflix, Prime Video e Disney+).',
          ),
          const SizedBox(height: 14),
          _sectionCard(
            icon: Icons.hub_rounded,
            color: AppColors.cyan,
            title: 'Fontes de Dados & Atribuições',
            body:
                '• Metadados de animes, mangás, personagens, dubladores e calendário: AniList GraphQL API e Jikan API (MyAnimeList).\n'
                '• Aberturas e encerramentos (OP/ED): AnimeThemes API.\n'
                '• Notícias em português: feeds públicos RSS (JBox, IntoxiAnime e Anime News Network).\n'
                '• Tradução sob demanda: MyMemory Translation API.',
          ),
          const SizedBox(height: 14),
          _sectionCard(
            icon: Icons.info_outline_rounded,
            color: AppColors.gold,
            title: 'Versão do Aplicativo',
            body:
                'AniPulse v1.0.0 • Flutter + Supabase\nDesenvolvido com foco em desempenho, dublagem PT-BR e experiência Offline-First.',
          ),
        ],
      ),
    );
  }

  Widget _sectionCard({
    required IconData icon,
    required Color color,
    required String title,
    required String body,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            body,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}
