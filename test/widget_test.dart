// Testes de widget do AniPulse (Animes, Mangás, Dubladores e Notícias).

import 'package:app/main.dart';
import 'package:app/models/anime/anime.dart';
import 'package:app/models/manga/manga.dart';
import 'package:app/screens/home_screen.dart';
import 'package:app/screens/splash_screen.dart';
import 'package:app/widgets/feature_carousel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('MyApp inicia e exibe a SplashScreen AniPulse', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MyApp());

    expect(find.byType(SplashScreen), findsOneWidget);
    expect(find.textContaining('AniPulse', findRichText: true), findsOneWidget);

    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('FeatureCarousel não quebra com lista vazia', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: FeatureCarousel(animes: []))),
    );

    expect(find.byType(FeatureCarousel), findsOneWidget);
  });

  testWidgets('HomeScreen renderiza navegação inferior com 5 abas e vitrine editorial', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});

    final sampleAnime = Anime.fromJson({
      'mal_id': 154587,
      'title': 'Sousou no Frieren',
      'images': {'jpg': {'image_url': ''}},
      'score': 9.1,
      'rank': 1,
      'popularity': 10,
      'status': 'FINISHED',
      'genres': [{'mal_id': 1, 'name': 'Action'}],
    });
    final sampleManga = Manga.fromJson({
      'mal_id': 30002,
      'title': 'Berserk',
      'images': {'jpg': {'image_url': ''}},
      'score': 9.4,
      'rank': 1,
      'popularity': 5,
      'status': 'PUBLISHING',
      'genres': [{'mal_id': 1, 'name': 'Action'}],
      'authors': [{'name': 'Kentaro Miura'}],
    });

    await tester.pumpWidget(
      MaterialApp(
        home: HomeScreen(animes: [sampleAnime], mangas: [sampleManga]),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.textContaining('AniPulse', findRichText: true), findsOneWidget);
    expect(find.text('Animes'), findsWidgets);
    expect(find.text('Mangás'), findsWidgets);
    expect(find.text('Explorar'), findsOneWidget);
    expect(find.text('Notícias'), findsOneWidget);
    expect(find.text('Perfil'), findsOneWidget);
    expect(find.text('Em Alta no Catálogo'), findsOneWidget);
  });
}
