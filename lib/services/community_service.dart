import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;
import '../config/supabase_config.dart';
import 'auth_service.dart';
import 'offline_cache_service.dart';
import 'user_library_service.dart';

class MediaReview {
  final String id;
  final String userId;
  final String authorName;
  final String authorHandle;
  final double rating;
  final String comment;
  final bool hasSpoiler;
  final DateTime updatedAt;

  const MediaReview({
    required this.id,
    required this.userId,
    required this.authorName,
    required this.authorHandle,
    required this.rating,
    required this.comment,
    required this.hasSpoiler,
    required this.updatedAt,
  });

  factory MediaReview.fromRow(Map<String, dynamic> row) => MediaReview(
    id: (row['id'] as String?) ?? '',
    userId: (row['user_id'] as String?) ?? '',
    authorName: (row['author_name'] as String?) ?? 'Usuário',
    authorHandle: (row['author_handle'] as String?) ?? '@anipulse',
    rating: (row['rating'] as num?)?.toDouble() ?? 0.0,
    comment: (row['comment'] as String?) ?? '',
    hasSpoiler: (row['has_spoiler'] as bool?) ?? false,
    updatedAt:
        DateTime.tryParse((row['updated_at'] as String?) ?? '') ??
        DateTime.now(),
  );
}

class CommunityMediaSummary {
  final double? averageScore;
  final int reviewCount;
  final List<MediaReview> reviews;

  const CommunityMediaSummary({
    this.averageScore,
    this.reviewCount = 0,
    this.reviews = const [],
  });
}

class CommunityService {
  static Future<CommunityMediaSummary> fetchCommunitySummary({
    required String mediaType,
    required int mediaId,
  }) async {
    if (!SupabaseConfig.isReady || OfflineCacheService.instance.isOffline) {
      return const CommunityMediaSummary();
    }
    try {
      final client = sb.Supabase.instance.client;
      final rows = await client
          .from('media_reviews')
          .select()
          .eq('media_type', mediaType)
          .eq('media_id', mediaId)
          .order('updated_at', ascending: false)
          .limit(30);

      final reviews =
          (rows as List<dynamic>)
              .whereType<Map<String, dynamic>>()
              .map(MediaReview.fromRow)
              .toList();

      if (reviews.isEmpty) {
        return const CommunityMediaSummary();
      }
      final sum = reviews.fold<double>(0, (acc, r) => acc + r.rating);
      return CommunityMediaSummary(
        averageScore: sum / reviews.length,
        reviewCount: reviews.length,
        reviews: reviews,
      );
    } catch (e) {
      debugPrint('Erro ao carregar reviews da comunidade: $e');
      return const CommunityMediaSummary();
    }
  }

  static Future<String?> upsertMyReview({
    required String mediaType,
    required int mediaId,
    required double rating,
    required String comment,
    required bool hasSpoiler,
  }) async {
    if (!SupabaseConfig.isReady) {
      return 'Serviço da comunidade indisponível no momento.';
    }
    if (OfflineCacheService.instance.isOffline) {
      return 'Conecte-se à internet para publicar sua review.';
    }
    final user = AuthService.instance.currentUser;
    if (user == null) {
      return 'Faça login na aba Perfil para publicar reviews na comunidade.';
    }

    final cleanComment = comment.trim();
    if (cleanComment.length > 800) {
      return 'A review deve ter no máximo 800 caracteres.';
    }

    try {
      final profile = UserLibraryService.instance.profile;
      final authorName =
          profile.displayName.trim().isNotEmpty
              ? profile.displayName.trim()
              : user.name;
      final authorHandle =
          profile.handle.trim().isNotEmpty ? profile.handle.trim() : user.handle;

      await sb.Supabase.instance.client.from('media_reviews').upsert({
        'user_id': user.id,
        'author_name': authorName,
        'author_handle': authorHandle,
        'media_type': mediaType,
        'media_id': mediaId,
        'rating': double.parse(rating.toStringAsFixed(1)),
        'comment': cleanComment,
        'has_spoiler': hasSpoiler,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }, onConflict: 'user_id,media_type,media_id');
      return null;
    } catch (e) {
      debugPrint('Erro ao salvar review: $e');
      return 'Não foi possível salvar sua review agora.';
    }
  }

  static Future<String?> deleteMyReview({
    required String mediaType,
    required int mediaId,
  }) async {
    final user = AuthService.instance.currentUser;
    if (!SupabaseConfig.isReady || user == null) return 'Não autenticado.';
    try {
      await sb.Supabase.instance.client
          .from('media_reviews')
          .delete()
          .eq('user_id', user.id)
          .eq('media_type', mediaType)
          .eq('media_id', mediaId);
      return null;
    } catch (e) {
      debugPrint('Erro ao excluir review: $e');
      return 'Não foi possível excluir sua review.';
    }
  }

  /// Compara sua lista na nuvem com outro usuário do AniPulse usando apenas o @usuário.
  static Future<({ProfileComparisonResult? result, String? error})>
  compareByHandle(String rawHandle) async {
    if (!SupabaseConfig.isReady || OfflineCacheService.instance.isOffline) {
      return (
        result: null,
        error: 'Conecte-se à internet para comparar pelo @usuário.',
      );
    }
    if (!AuthService.instance.isAuthenticated) {
      return (
        result: null,
        error: 'Faça login na sua conta para comparar perfis pelo @usuário.',
      );
    }
    final clean = rawHandle.trim();
    if (clean.length < 2) {
      return (result: null, error: 'Digite um @usuário válido.');
    }
    try {
      final resp = await sb.Supabase.instance.client.rpc(
        'compare_profiles_by_handle',
        params: {'target_handle': clean},
      );
      if (resp is! Map<String, dynamic>) {
        return (result: null, error: 'Resposta inválida do servidor.');
      }
      if (resp['ok'] != true) {
        return (
          result: null,
          error: (resp['error'] as String?) ?? 'Usuário não encontrado.',
        );
      }
      final titles =
          (resp['commonTitles'] as List<dynamic>? ?? [])
              .map((e) => e.toString())
              .toList();
      return (
        result: ProfileComparisonResult(
          friendName:
              '${resp['friendName'] ?? 'Amigo'} (${resp['friendHandle'] ?? clean})',
          commonCount: (resp['commonCount'] as num?)?.toInt() ?? 0,
          affinityPercent: (resp['affinityPercent'] as num?)?.toInt() ?? 0,
          commonTitles: titles,
        ),
        error: null,
      );
    } catch (e) {
      debugPrint('Erro ao comparar por handle: $e');
      return (
        result: null,
        error: 'Não foi possível comparar agora. Tente novamente.',
      );
    }
  }
}
