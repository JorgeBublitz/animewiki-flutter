import '../character.dart';
import '../image.dart';

class VoicedCharacterRole {
  final Character character;
  final String animeTitle;
  final String role;
  final String animeCoverUrl;

  VoicedCharacterRole({
    required this.character,
    required this.animeTitle,
    required this.role,
    required this.animeCoverUrl,
  });
}

class VoiceActorDetail {
  final int id;
  final String name;
  final String? nativeName;
  final String language;
  final Images images;
  final String? bio;
  final String? homeTown;
  final String? birthDate;
  final int favorites;
  final String url;
  final List<VoicedCharacterRole> characters;

  VoiceActorDetail({
    required this.id,
    required this.name,
    this.nativeName,
    required this.language,
    required this.images,
    this.bio,
    this.homeTown,
    this.birthDate,
    required this.favorites,
    required this.url,
    required this.characters,
  });
}
