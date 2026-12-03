import 'package:flutter/material.dart';
import '../colors/app_colors.dart';
import '../services/user_library_service.dart';

class LibraryActionBar extends StatelessWidget {
  final int mediaId;
  final String mediaType; // 'anime' | 'manga'
  final String title;
  final String imageUrl;
  final double globalScore;
  final int? totalCount;

  const LibraryActionBar({
    super.key,
    required this.mediaId,
    required this.mediaType,
    required this.title,
    required this.imageUrl,
    required this.globalScore,
    this.totalCount,
  });

  bool get _isManga => mediaType == 'manga';

  @override
  Widget build(BuildContext context) {
    final service = UserLibraryService.instance;
    return ListenableBuilder(
      listenable: service,
      builder: (context, _) {
        final entry = service.getEntry(mediaType, mediaId);
        final status = entry?.status;
        final isFav = entry?.isFavorite ?? false;
        final userScore = entry?.userScore;

        return Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: () => _openTrackerSheet(context, entry),
                style: FilledButton.styleFrom(
                  backgroundColor:
                      status != null ? status.color : AppColors.accent,
                  foregroundColor:
                      status == WatchStatus.completed
                          ? Colors.black
                          : Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: Icon(
                  status?.icon ?? Icons.add_rounded,
                  size: 19,
                ),
                label: Text(
                  status != null
                      ? status.label(isManga: _isManga)
                      : 'Minha Lista',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            InkWell(
              onTap: () => _openTrackerSheet(context, entry),
              borderRadius: BorderRadius.circular(14),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 11,
                ),
                decoration: BoxDecoration(
                  color:
                      userScore != null
                          ? AppColors.gold.withValues(alpha: 0.16)
                          : AppColors.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color:
                        userScore != null
                            ? AppColors.gold.withValues(alpha: 0.65)
                            : AppColors.border,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      userScore != null
                          ? Icons.star_rounded
                          : Icons.star_outline_rounded,
                      size: 18,
                      color:
                          userScore != null
                              ? AppColors.gold
                              : AppColors.textSecondary,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      userScore != null
                          ? userScore.toStringAsFixed(1)
                          : 'Avaliar',
                      style: TextStyle(
                        color:
                            userScore != null
                                ? AppColors.gold
                                : AppColors.textPrimary,
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 10),
            InkWell(
              onTap: () async {
                await service.toggleFavorite(
                  id: mediaId,
                  mediaType: mediaType,
                  title: title,
                  imageUrl: imageUrl,
                  globalScore: globalScore,
                  totalCount: totalCount,
                );
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).hideCurrentSnackBar();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      !isFav
                          ? 'Adicionado aos Favoritos ❤️'
                          : 'Removido dos Favoritos',
                    ),
                    duration: const Duration(seconds: 2),
                    backgroundColor: AppColors.surfaceLight,
                  ),
                );
              },
              borderRadius: BorderRadius.circular(14),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color:
                      isFav
                          ? AppColors.accent.withValues(alpha: 0.2)
                          : AppColors.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: isFav ? AppColors.accent : AppColors.border,
                  ),
                ),
                child: Icon(
                  isFav
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  size: 20,
                  color: isFav ? AppColors.accent : AppColors.textSecondary,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  void _openTrackerSheet(BuildContext context, LibraryEntry? existing) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder:
          (_) => _TrackerBottomSheet(
            mediaId: mediaId,
            mediaType: mediaType,
            title: title,
            imageUrl: imageUrl,
            globalScore: globalScore,
            totalCount: totalCount,
            existing: existing,
          ),
    );
  }
}

class _TrackerBottomSheet extends StatefulWidget {
  final int mediaId;
  final String mediaType;
  final String title;
  final String imageUrl;
  final double globalScore;
  final int? totalCount;
  final LibraryEntry? existing;

  const _TrackerBottomSheet({
    required this.mediaId,
    required this.mediaType,
    required this.title,
    required this.imageUrl,
    required this.globalScore,
    this.totalCount,
    this.existing,
  });

  @override
  State<_TrackerBottomSheet> createState() => _TrackerBottomSheetState();
}

class _TrackerBottomSheetState extends State<_TrackerBottomSheet> {
  WatchStatus? _status;
  bool _isFavorite = false;
  double? _userScore;
  int _progress = 0;

  bool get _isManga => widget.mediaType == 'manga';

  @override
  void initState() {
    super.initState();
    _status = widget.existing?.status ?? WatchStatus.watching;
    _isFavorite = widget.existing?.isFavorite ?? false;
    _userScore = widget.existing?.userScore;
    _progress = widget.existing?.progress ?? 0;
  }

  Future<void> _save() async {
    final entry = LibraryEntry(
      id: widget.mediaId,
      mediaType: widget.mediaType,
      title: widget.title,
      imageUrl: widget.imageUrl,
      globalScore: widget.globalScore,
      totalCount: widget.totalCount,
      status: _status,
      isFavorite: _isFavorite,
      userScore: _userScore,
      progress: _progress,
      updatedAt: DateTime.now(),
    );
    await UserLibraryService.instance.upsertEntry(entry);
    if (mounted) Navigator.pop(context);
  }

  Future<void> _remove() async {
    await UserLibraryService.instance.removeEntry(
      widget.mediaType,
      widget.mediaId,
    );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final unit = _isManga ? 'capítulos' : 'episódios';
    final maxCount = widget.totalCount;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        14,
        20,
        MediaQuery.of(context).viewInsets.bottom + 24,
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
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Text(
                    widget.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => setState(() => _isFavorite = !_isFavorite),
                  icon: Icon(
                    _isFavorite
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
                    color: _isFavorite ? AppColors.accent : AppColors.textSecondary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            const Text(
              'Status na Minha Lista',
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children:
                  WatchStatus.values.map((s) {
                    final selected = _status == s;
                    return ChoiceChip(
                      selected: selected,
                      onSelected: (_) => setState(() => _status = s),
                      avatar: Icon(
                        s.icon,
                        size: 16,
                        color:
                            selected
                                ? (s == WatchStatus.completed
                                    ? Colors.black
                                    : Colors.white)
                                : s.color,
                      ),
                      label: Text(s.label(isManga: _isManga)),
                      selectedColor: s.color,
                      backgroundColor: AppColors.surfaceLight,
                      labelStyle: TextStyle(
                        color:
                            selected
                                ? (s == WatchStatus.completed
                                    ? Colors.black
                                    : Colors.white)
                                : AppColors.textPrimary,
                        fontWeight: FontWeight.w700,
                        fontSize: 12.5,
                      ),
                      side: BorderSide(
                        color: selected ? s.color : AppColors.border,
                      ),
                    );
                  }).toList(),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                const Text(
                  'Sua Nota no AniPulse',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.gold.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.star_rounded,
                        size: 16,
                        color: AppColors.gold,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        _userScore != null
                            ? '${_userScore!.toStringAsFixed(1)} / 10'
                            : 'Sem nota',
                        style: const TextStyle(
                          color: AppColors.gold,
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            SliderTheme(
              data: SliderTheme.of(context).copyWith(
                activeTrackColor: AppColors.gold,
                inactiveTrackColor: AppColors.surfaceLight,
                thumbColor: AppColors.gold,
                overlayColor: AppColors.gold.withValues(alpha: 0.2),
              ),
              child: Slider(
                value: _userScore ?? 0.0,
                min: 0.0,
                max: 10.0,
                divisions: 20,
                onChanged:
                    (v) => setState(() => _userScore = v == 0.0 ? null : v),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Text(
                  'Progresso ($unit)',
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                IconButton.filledTonal(
                  onPressed:
                      _progress > 0
                          ? () => setState(() => _progress--)
                          : null,
                  style: IconButton.styleFrom(
                    backgroundColor: AppColors.surfaceLight,
                    foregroundColor: AppColors.textPrimary,
                  ),
                  icon: const Icon(Icons.remove_rounded, size: 18),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Text(
                    maxCount != null && maxCount > 0
                        ? '$_progress / $maxCount'
                        : '$_progress',
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                    ),
                  ),
                ),
                IconButton.filledTonal(
                  onPressed: () {
                    setState(() {
                      if (maxCount == null ||
                          maxCount == 0 ||
                          _progress < maxCount) {
                        _progress++;
                        if (maxCount != null &&
                            maxCount > 0 &&
                            _progress >= maxCount) {
                          _status = WatchStatus.completed;
                        }
                      }
                    });
                  },
                  style: IconButton.styleFrom(
                    backgroundColor: AppColors.accent,
                    foregroundColor: Colors.white,
                  ),
                  icon: const Icon(Icons.add_rounded, size: 18),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                if (widget.existing != null) ...[
                  OutlinedButton(
                    onPressed: _remove,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.accent,
                      side: const BorderSide(color: AppColors.border),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text('Remover'),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: FilledButton(
                    onPressed: _save,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.accent,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text(
                      'Salvar na Minha Lista',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14.5,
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
  }
}
