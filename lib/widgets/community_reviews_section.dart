import 'package:flutter/material.dart';
import '../colors/app_colors.dart';
import '../screens/auth/auth_screen.dart';
import '../services/auth_service.dart';
import '../services/community_service.dart';
import '../utils/app_page_route.dart';

/// Seção de Nota Própria da Comunidade AniPulse + Mini-Reviews com proteção de Spoiler (Supabase).
class CommunityReviewsSection extends StatefulWidget {
  final String mediaType; // 'anime' | 'manga'
  final int mediaId;
  final String mediaTitle;

  const CommunityReviewsSection({
    super.key,
    required this.mediaType,
    required this.mediaId,
    required this.mediaTitle,
  });

  @override
  State<CommunityReviewsSection> createState() =>
      _CommunityReviewsSectionState();
}

class _CommunityReviewsSectionState extends State<CommunityReviewsSection> {
  late Future<CommunityMediaSummary> _summaryFuture;
  final Set<String> _revealedSpoilers = {};

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _summaryFuture = CommunityService.fetchCommunitySummary(
      mediaType: widget.mediaType,
      mediaId: widget.mediaId,
    );
  }

  Future<void> _openWriteReviewSheet(MediaReview? existing) async {
    if (!AuthService.instance.isAuthenticated) {
      final loggedIn = await AppNav.push<bool>(
        context,
        const AuthScreen(startInRegisterMode: false),
      );
      if (loggedIn != true || !mounted) return;
    }

    double rating = existing?.rating ?? 8.5;
    bool hasSpoiler = existing?.hasSpoiler ?? false;
    final ctrl = TextEditingController(text: existing?.comment ?? '');
    bool saving = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder:
          (ctx) => StatefulBuilder(
            builder: (ctx, setSheetState) {
              return Padding(
                padding: EdgeInsets.fromLTRB(
                  20,
                  16,
                  20,
                  MediaQuery.of(ctx).viewInsets.bottom + 24,
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          decoration: BoxDecoration(
                            color: AppColors.border,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'Sua Review • ${widget.mediaTitle}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          const Text(
                            'Nota AniPulse',
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                          const Spacer(),
                          const Icon(
                            Icons.star_rounded,
                            color: AppColors.gold,
                            size: 18,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '${rating.toStringAsFixed(1)} / 10',
                            style: const TextStyle(
                              color: AppColors.gold,
                              fontWeight: FontWeight.w900,
                              fontSize: 15,
                            ),
                          ),
                        ],
                      ),
                      Slider(
                        value: rating,
                        min: 0.5,
                        max: 10.0,
                        divisions: 19,
                        activeColor: AppColors.gold,
                        onChanged: (v) => setSheetState(() => rating = v),
                      ),
                      TextField(
                        controller: ctrl,
                        maxLines: 4,
                        maxLength: 800,
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 14,
                        ),
                        decoration: InputDecoration(
                          hintText:
                              'O que você achou? (animação, história, dublagem...)',
                          hintStyle: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 13,
                          ),
                          filled: true,
                          fillColor: AppColors.bg,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: const BorderSide(
                              color: AppColors.border,
                            ),
                          ),
                        ),
                      ),
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        activeTrackColor: AppColors.rose,
                        title: const Text(
                          'Contém Spoiler (ocultar texto até tocar)',
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        value: hasSpoiler,
                        onChanged: (v) => setSheetState(() => hasSpoiler = v),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          if (existing != null) ...[
                            OutlinedButton(
                              onPressed:
                                  saving
                                      ? null
                                      : () async {
                                        setSheetState(() => saving = true);
                                        await CommunityService.deleteMyReview(
                                          mediaType: widget.mediaType,
                                          mediaId: widget.mediaId,
                                        );
                                        if (!ctx.mounted) return;
                                        Navigator.pop(ctx);
                                        if (mounted) setState(_reload);
                                      },
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.rose,
                                side: const BorderSide(color: AppColors.border),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              child: const Text('Excluir'),
                            ),
                            const SizedBox(width: 10),
                          ],
                          Expanded(
                            child: FilledButton(
                              onPressed:
                                  saving
                                      ? null
                                      : () async {
                                        setSheetState(() => saving = true);
                                        final err =
                                            await CommunityService.upsertMyReview(
                                              mediaType: widget.mediaType,
                                              mediaId: widget.mediaId,
                                              rating: rating,
                                              comment: ctrl.text,
                                              hasSpoiler: hasSpoiler,
                                            );
                                        if (!ctx.mounted) return;
                                        if (err != null) {
                                          setSheetState(() => saving = false);
                                          ScaffoldMessenger.of(ctx).showSnackBar(
                                            SnackBar(content: Text(err)),
                                          );
                                        } else {
                                          Navigator.pop(ctx);
                                          if (mounted) setState(_reload);
                                        }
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
                              child: Text(
                                saving ? 'Publicando...' : 'Publicar Review',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final myUserId = AuthService.instance.currentUser?.id;

    return FutureBuilder<CommunityMediaSummary>(
      future: _summaryFuture,
      builder: (context, snapshot) {
        final summary = snapshot.data ?? const CommunityMediaSummary();
        MediaReview? myReview;
        if (myUserId != null) {
          for (final r in summary.reviews) {
            if (r.userId == myUserId) {
              myReview = r;
              break;
            }
          }
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  height: 20,
                  width: 4,
                  decoration: BoxDecoration(
                    color: AppColors.accent,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Comunidade AniPulse',
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: () => _openWriteReviewSheet(myReview),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.accentSoft,
                  ),
                  icon: Icon(
                    myReview != null
                        ? Icons.edit_note_rounded
                        : Icons.rate_review_rounded,
                    size: 18,
                  ),
                  label: Text(
                    myReview != null ? 'Editar review' : 'Avaliar',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.gold.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: AppColors.gold.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.star_rounded,
                          color: AppColors.gold,
                          size: 20,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          summary.averageScore != null
                              ? summary.averageScore!.toStringAsFixed(1)
                              : '—',
                          style: const TextStyle(
                            color: AppColors.gold,
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Nota Própria do AniPulse',
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          summary.reviewCount == 0
                              ? 'Seja o primeiro a avaliar esta obra!'
                              : '${summary.reviewCount} ${summary.reviewCount == 1 ? 'avaliação da comunidade' : 'avaliações da comunidade'}',
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (summary.reviews.isNotEmpty) ...[
              const SizedBox(height: 12),
              ...summary.reviews.take(5).map((r) {
                final hidden =
                    r.hasSpoiler && !_revealedSpoilers.contains(r.id);
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 14,
                            backgroundColor: AppColors.accent.withValues(
                              alpha: 0.2,
                            ),
                            child: Text(
                              r.authorName.isNotEmpty
                                  ? r.authorName[0].toUpperCase()
                                  : 'A',
                              style: const TextStyle(
                                color: AppColors.accentSoft,
                                fontWeight: FontWeight.w900,
                                fontSize: 12,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  r.authorName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: AppColors.textPrimary,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 13,
                                  ),
                                ),
                                Text(
                                  r.authorHandle,
                                  style: const TextStyle(
                                    color: AppColors.textSecondary,
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.gold.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.star_rounded,
                                  size: 13,
                                  color: AppColors.gold,
                                ),
                                const SizedBox(width: 3),
                                Text(
                                  r.rating.toStringAsFixed(1),
                                  style: const TextStyle(
                                    color: AppColors.gold,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      if (r.comment.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        if (hidden)
                          InkWell(
                            onTap:
                                () => setState(
                                  () => _revealedSpoilers.add(r.id),
                                ),
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: AppColors.rose.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: AppColors.rose.withValues(alpha: 0.4),
                                ),
                              ),
                              child: const Row(
                                children: [
                                  Icon(
                                    Icons.visibility_off_rounded,
                                    color: AppColors.rose,
                                    size: 16,
                                  ),
                                  SizedBox(width: 8),
                                  Text(
                                    'Contém spoiler • Toque para revelar',
                                    style: TextStyle(
                                      color: AppColors.rose,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                        else
                          Text(
                            r.comment,
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 13.5,
                              height: 1.45,
                            ),
                          ),
                      ],
                    ],
                  ),
                );
              }),
            ],
          ],
        );
      },
    );
  }
}
