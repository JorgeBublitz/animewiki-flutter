import 'package:flutter/material.dart';
import '../colors/app_colors.dart';
import '../models/dublagem/voice.dart';
import '../screens/dublagem/voice_actor_detail_screen.dart';

class VoiceCard extends StatelessWidget {
  final Voice voice;
  final bool compactMode;
  final VoidCallback? onTap;

  const VoiceCard({
    super.key,
    required this.voice,
    this.compactMode = false,
    this.onTap,
  });

  /// Retorna o código ISO do país correspondente ao idioma
  String? _getCountryCode(String lang) {
    final l = lang.toLowerCase();
    if (l.contains('portuguese')) return 'br';
    if (l.contains('japanese')) return 'jp';
    if (l.contains('english')) return 'us';
    if (l.contains('spanish')) return 'es';
    if (l.contains('french')) return 'fr';
    if (l.contains('german')) return 'de';
    if (l.contains('italian')) return 'it';
    if (l.contains('russian')) return 'ru';
    if (l.contains('korean')) return 'kr';
    if (l.contains('chinese')) return 'cn';
    if (l.contains('dutch')) return 'nl';
    return null;
  }

  String _shortLanguageLabel(String lang) {
    final l = lang.toLowerCase();
    if (l.contains('portuguese')) return 'PT-BR';
    if (l.contains('japanese')) return 'Original';
    if (l.contains('english')) return 'EN';
    if (l.contains('spanish')) return 'ES';
    if (l.contains('french')) return 'FR';
    if (l.contains('german')) return 'DE';
    if (l.contains('italian')) return 'IT';
    if (l.contains('korean')) return 'KR';
    return lang;
  }

  @override
  Widget build(BuildContext context) {
    final double cardWidth = compactMode ? 105 : 118;
    final String? countryCode = _getCountryCode(voice.language);
    final String imgUrl = voice.person.images.jpg.imageUrl;

    return SizedBox(
      width: cardWidth,
      child: Card(
        elevation: 4,
        color: AppColors.cor2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          splashColor: Colors.white24,
          onTap:
              onTap ??
              () {
                if (voice.person.malId > 0) {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => VoiceActorDetailScreen(voice: voice),
                    ),
                  );
                }
              },
          child: Stack(
            children: [
              // Imagem do dublador
              AspectRatio(
                aspectRatio: 3 / 4,
                child:
                    imgUrl.isEmpty
                        ? Container(
                          color: AppColors.cor1,
                          child: const Center(
                            child: Icon(
                              Icons.person,
                              size: 40,
                              color: Colors.white54,
                            ),
                          ),
                        )
                        : Image.network(
                          imgUrl,
                          fit: BoxFit.cover,
                          loadingBuilder: (ctx, child, progress) {
                            if (progress == null) return child;
                            return const Center(
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.cor4,
                              ),
                            );
                          },
                          errorBuilder:
                              (_, __, ___) => Container(
                                color: AppColors.cor1,
                                child: const Center(
                                  child: Icon(
                                    Icons.person_off,
                                    size: 40,
                                    color: Colors.white54,
                                  ),
                                ),
                              ),
                        ),
              ),

              // Bandeira + selo do idioma
              Positioned(
                top: 6,
                left: 6,
                right: 6,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    if (countryCode != null)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: Image.asset(
                          'icons/flags/png/$countryCode.png',
                          package: 'country_icons',
                          width: 22,
                          height: 15,
                          fit: BoxFit.cover,
                        ),
                      ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color:
                            voice.language.toLowerCase().contains('portuguese')
                                ? Colors.green.shade700
                                : Colors.black.withValues(alpha: 0.72),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        _shortLanguageLabel(voice.language),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 9.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Nome do dublador com gradiente suave
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(6, 16, 6, 6),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.transparent,
                        Colors.black.withValues(alpha: 0.9),
                      ],
                    ),
                  ),
                  child: Text(
                    voice.person.name,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: compactMode ? 11.5 : 12.5,
                      fontWeight: FontWeight.bold,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
