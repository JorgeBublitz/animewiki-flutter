import 'package:flutter/material.dart';
import '../api_service.dart';
import '../colors/app_colors.dart';

/// Card Obsidian para Sinopse/Biografia com expansão suave e tradução sob demanda para PT-BR.
class TranslatableTextCard extends StatefulWidget {
  final String title;
  final String text;
  final String expandLabel;

  const TranslatableTextCard({
    super.key,
    required this.title,
    required this.text,
    this.expandLabel = 'Ler completo',
  });

  @override
  State<TranslatableTextCard> createState() => _TranslatableTextCardState();
}

class _TranslatableTextCardState extends State<TranslatableTextCard> {
  bool _expanded = false;
  bool _translating = false;
  bool _showTranslated = false;
  String? _translatedText;

  Future<void> _toggleTranslate() async {
    if (_showTranslated) {
      setState(() => _showTranslated = false);
      return;
    }
    if (_translatedText != null) {
      setState(() => _showTranslated = true);
      return;
    }
    setState(() => _translating = true);
    final res = await ApiService.traduzirParaPtBr(widget.text);
    if (!mounted) return;
    setState(() {
      _translating = false;
      if (res != null && res.isNotEmpty) {
        _translatedText = res;
        _showTranslated = true;
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Não foi possível traduzir agora (verifique sua conexão).'),
            backgroundColor: AppColors.surfaceLight,
          ),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final display =
        (_showTranslated && _translatedText != null)
            ? _translatedText!
            : widget.text;
    final canTranslate =
        widget.text.trim().length > 25 &&
        !widget.text.toLowerCase().contains('indisponível') &&
        !widget.text.toLowerCase().contains('não disponível');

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
            Expanded(
              child: Text(
                widget.title,
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            if (canTranslate)
              TextButton.icon(
                onPressed: _translating ? null : _toggleTranslate,
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.cyan,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                ),
                icon:
                    _translating
                        ? const SizedBox(
                          width: 13,
                          height: 13,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.cyan,
                          ),
                        )
                        : const Icon(Icons.translate_rounded, size: 15),
                label: Text(
                  _showTranslated ? 'Ver original' : 'Traduzir PT-BR',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AnimatedCrossFade(
                firstChild: Text(
                  display,
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 14,
                    height: 1.55,
                  ),
                ),
                secondChild: Text(
                  display,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 14,
                    height: 1.55,
                  ),
                ),
                crossFadeState:
                    _expanded
                        ? CrossFadeState.showSecond
                        : CrossFadeState.showFirst,
                duration: const Duration(milliseconds: 240),
              ),
              if (display.length > 210) ...[
                const SizedBox(height: 8),
                InkWell(
                  onTap: () => setState(() => _expanded = !_expanded),
                  child: Text(
                    _expanded ? 'Mostrar menos' : widget.expandLabel,
                    style: const TextStyle(
                      color: AppColors.accentSoft,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
