import 'package:flutter/material.dart';
import '../../api_service.dart';
import '../../colors/app_colors.dart';
import '../../models/anime/anime_person.dart';
import '../../models/dublagem/voice.dart';
import '../../models/dublagem/voice_actor_detail.dart';
import '../../utils/app_page_route.dart';
import '../anime/anime_person_detail_screen.dart';

class VoiceActorDetailScreen extends StatefulWidget {
  final Voice voice;

  const VoiceActorDetailScreen({super.key, required this.voice});

  @override
  State<VoiceActorDetailScreen> createState() => _VoiceActorDetailScreenState();
}

class _VoiceActorDetailScreenState extends State<VoiceActorDetailScreen> {
  late Future<VoiceActorDetail> _detailFuture;
  bool _expandedBio = false;

  @override
  void initState() {
    super.initState();
    _detailFuture = ApiService.detalhesDublador(widget.voice.person.malId);
  }

  void _reload() {
    setState(() {
      _detailFuture = ApiService.detalhesDublador(widget.voice.person.malId);
    });
  }

  String _formatLanguage(String lang) {
    final l = lang.toLowerCase();
    if (l.contains('portuguese')) return 'Português (BR)';
    if (l.contains('japanese')) return 'Japonês (Original)';
    if (l.contains('english')) return 'Inglês';
    if (l.contains('spanish')) return 'Espanhol';
    if (l.contains('french')) return 'Francês';
    if (l.contains('german')) return 'Alemão';
    if (l.contains('italian')) return 'Italiano';
    if (l.contains('korean')) return 'Coreano';
    return lang.isEmpty ? 'N/A' : lang;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.cor1,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: AppColors.cor2,
        title: Text(
          widget.voice.person.name,
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 19,
            color: Colors.white,
          ),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: 'Voltar para o início',
            icon: const Icon(Icons.home_rounded, color: Colors.white),
            onPressed: () => AppNav.goHome(context),
          ),
        ],
      ),
      body: FutureBuilder<VoiceActorDetail>(
        future: _detailFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: AppColors.cor4),
            );
          }

          if (snapshot.hasError || !snapshot.hasData) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.error_outline,
                      color: Colors.white70,
                      size: 48,
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Não foi possível carregar os detalhes deste dublador.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white70, fontSize: 15),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton.icon(
                      onPressed: _reload,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Tentar novamente'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.cor4,
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          final detail = snapshot.data!;
          final imageUrl =
              detail.images.jpg.imageUrl.isNotEmpty
                  ? detail.images.jpg.imageUrl
                  : widget.voice.person.images.jpg.imageUrl;

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Cabeçalho do dublador
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: SizedBox(
                        width: 120,
                        height: 165,
                        child:
                            imageUrl.isEmpty
                                ? Container(
                                  color: AppColors.cor2,
                                  child: const Icon(
                                    Icons.person,
                                    color: Colors.white54,
                                    size: 48,
                                  ),
                                )
                                : Image.network(
                                  imageUrl,
                                  fit: BoxFit.cover,
                                  errorBuilder:
                                      (_, __, ___) => Container(
                                        color: AppColors.cor2,
                                        child: const Icon(
                                          Icons.person,
                                          color: Colors.white54,
                                          size: 48,
                                        ),
                                      ),
                                ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            detail.name,
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                          if (detail.nativeName != null &&
                              detail.nativeName!.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              detail.nativeName!,
                              style: const TextStyle(
                                fontSize: 14,
                                color: Colors.white60,
                              ),
                            ),
                          ],
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.cor4,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              _formatLanguage(
                                detail.language.isNotEmpty
                                    ? detail.language
                                    : widget.voice.language,
                              ),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          if (detail.birthDate != null)
                            _infoLine('Nascimento', detail.birthDate!),
                          if (detail.homeTown != null &&
                              detail.homeTown!.isNotEmpty)
                            _infoLine('Origem', detail.homeTown!),
                          _infoLine('Favoritos', '${detail.favorites}'),
                        ],
                      ),
                    ),
                  ],
                ),

                // Biografia
                if (detail.bio != null && detail.bio!.isNotEmpty) ...[
                  const SizedBox(height: 24),
                  const Text(
                    'Sobre o Dublador',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.cor2,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          detail.bio!,
                          maxLines: _expandedBio ? null : 5,
                          overflow:
                              _expandedBio
                                  ? TextOverflow.visible
                                  : TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 14,
                            height: 1.45,
                          ),
                        ),
                        if (detail.bio!.length > 220)
                          TextButton(
                            onPressed:
                                () => setState(() => _expandedBio = !_expandedBio),
                            style: TextButton.styleFrom(
                              padding: EdgeInsets.zero,
                              foregroundColor: AppColors.cor4,
                            ),
                            child: Text(
                              _expandedBio ? 'Mostrar menos' : 'Mostrar mais',
                            ),
                          ),
                      ],
                    ),
                  ),
                ],

                // Personagens dublados
                const SizedBox(height: 24),
                Text(
                  'Personagens Dublados (${detail.characters.length})',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 12),
                if (detail.characters.isEmpty)
                  const Text(
                    'Nenhum personagem listado para este dublador.',
                    style: TextStyle(color: Colors.white54),
                  )
                else
                  ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: detail.characters.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final role = detail.characters[index];
                      return InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder:
                                  (_) => AnimePersonDetailScreen(
                                    animePerson: AnimePerson(
                                      character: role.character,
                                      role: role.role,
                                      favorites: role.character.favorite ?? 0,
                                      voiceActors: const [],
                                    ),
                                  ),
                            ),
                          );
                        },
                        child: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppColors.cor2,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: SizedBox(
                                  width: 54,
                                  height: 74,
                                  child:
                                      role.character.images.jpg.imageUrl.isEmpty
                                          ? Container(
                                            color: AppColors.cor1,
                                            child: const Icon(
                                              Icons.person,
                                              color: Colors.white54,
                                            ),
                                          )
                                          : Image.network(
                                            role.character.images.jpg.imageUrl,
                                            fit: BoxFit.cover,
                                            errorBuilder:
                                                (_, __, ___) => Container(
                                                  color: AppColors.cor1,
                                                  child: const Icon(
                                                    Icons.person,
                                                    color: Colors.white54,
                                                  ),
                                                ),
                                          ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      role.character.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 15,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      role.animeTitle,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white70,
                                        fontSize: 13,
                                      ),
                                    ),
                                    if (role.role.isNotEmpty) ...[
                                      const SizedBox(height: 4),
                                      Text(
                                        role.role == 'Main'
                                            ? 'Principal'
                                            : role.role == 'Supporting'
                                            ? 'Secundário'
                                            : role.role,
                                        style: const TextStyle(
                                          color: Colors.amberAccent,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              const Icon(
                                Icons.chevron_right,
                                color: Colors.white54,
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _infoLine(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: RichText(
        text: TextSpan(
          children: [
            TextSpan(
              text: '$label: ',
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            TextSpan(
              text: value,
              style: const TextStyle(color: Colors.white, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }
}
