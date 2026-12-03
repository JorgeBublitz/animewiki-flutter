import 'package:app/services/user_library_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('UserLibraryService gerencia favoritos, notas, progresso e perfil', () async {
    SharedPreferences.setMockInitialValues({});
    final service = UserLibraryService.instance;
    await service.ensureLoaded();

    // Limpa estado residual entre execuções
    for (final e in List<LibraryEntry>.from(service.allEntries)) {
      await service.removeEntry(e.mediaType, e.id);
    }

    await service.upsertEntry(
      LibraryEntry(
        id: 154587,
        mediaType: 'anime',
        title: 'Sousou no Frieren',
        imageUrl: 'https://example.com/frieren.jpg',
        globalScore: 9.1,
        totalCount: 28,
        status: WatchStatus.watching,
        isFavorite: true,
        userScore: 9.5,
        progress: 27,
        updatedAt: DateTime.now(),
      ),
    );

    expect(service.totalCount, 1);
    expect(service.watchingCount, 1);
    expect(service.favoritesCount, 1);
    expect(service.averageUserScore, 9.5);

    // +1 episódio no 27/28 deve auto-concluir o anime
    await service.incrementProgress('anime', 154587);
    final updated = service.getEntry('anime', 154587);
    expect(updated?.progress, 28);
    expect(updated?.status, WatchStatus.completed);
    expect(service.completedCount, 1);

    // Edição de perfil
    await service.updateProfile(
      service.profile.copyWith(displayName: 'Jorge', handle: '@jorge'),
    );
    expect(service.profile.displayName, 'Jorge');
    expect(service.profile.handle, '@jorge');
  });
}
