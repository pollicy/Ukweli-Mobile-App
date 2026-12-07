import 'package:material_ui/material_ui.dart';

import '../../../data/services/tiny_voca_tts_service.dart';
import '../theme/ukweli_theme.dart';

/// Tactile offline voice playback button backed by `tiny-voca`.
///
/// Reflects loading, synthesizing, and speaking states clearly with ≥48dp
/// accessible touch target height.
class TtsListenButton extends StatelessWidget {
  const TtsListenButton({
    super.key,
    required this.itemId,
    required this.ttsService,
    required this.onPlay,
    this.label = 'Listen',
    this.compact = false,
  });

  final String itemId;
  final TinyVocaTtsService ttsService;
  final VoidCallback onPlay;
  final String label;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return ValueListenableBuilder<TtsPlaybackState>(
      valueListenable: ttsService.state,
      builder: (context, state, _) {
        final isMine = state.isActiveFor(itemId);
        final isPreparing = isMine &&
            (state.status == TtsStatus.loadingModel ||
                state.status == TtsStatus.synthesizing);
        final isSpeaking = isMine && state.status == TtsStatus.speaking;

        final bgColor = isMine
            ? colors.primary
            : colors.surfaceContainer;
        final fgColor = isMine ? colors.onPrimary : colors.onSurface;

        final text = isPreparing
            ? 'Preparing voice…'
            : isSpeaking
                ? 'Stop listening'
                : label;

        return Semantics(
          button: true,
          label: text,
          child: Material(
            color: bgColor,
            borderRadius: BorderRadius.circular(UkweliSpacing.chipRadius),
            child: InkWell(
              onTap: isMine ? () => ttsService.stop() : onPlay,
              borderRadius: BorderRadius.circular(UkweliSpacing.chipRadius),
              child: Container(
                constraints: BoxConstraints(
                  minHeight: compact ? 38 : 44,
                  minWidth: 48,
                ),
                padding: EdgeInsets.symmetric(
                  horizontal: compact ? 12 : 14,
                  vertical: compact ? 8 : 10,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(UkweliSpacing.chipRadius),
                  border: Border.all(
                    color: isMine ? colors.primary : colors.outlineVariant,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isPreparing)
                      SizedBox(
                        width: 15,
                        height: 15,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: fgColor,
                        ),
                      )
                    else
                      Icon(
                        isSpeaking
                            ? Icons.stop_circle_outlined
                            : Icons.volume_up_rounded,
                        size: 18,
                        color: fgColor,
                      ),
                    const SizedBox(width: 8),
                    Text(
                      text,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: fgColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
