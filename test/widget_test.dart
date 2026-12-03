// Testes de widget do AnimeWiki Flutter (OtakuHub).
//
// Verificam a inicialização da SplashScreen, a renderização da HomeScreen
// (incluindo itens repetidos entre Top 10 e Ação sem colisão de Hero tags)
// e a segurança do FeatureCarousel com lista vazia.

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
  testWidgets('MyApp inicia e exibe a SplashScreen', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MyApp());

    expect(find.byType(SplashScreen), findsOneWidget);
    expect(find.text('Otaku Hub'), findsOneWidget);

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

  testWidgets('HomeScreen renderiza abas Animes e Mangás sem colisão de Hero', (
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

    expect(find.text('Otaku Hub'), findsOneWidget);
    expect(find.text('Animes'), findsOneWidget);
    expect(find.text('Mangás'), findsOneWidget);
    expect(find.text('Top 10 Animes'), findsOneWidget);
  });
}
