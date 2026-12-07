import 'package:material_ui/material_ui.dart';

import '../theme/ukweli_theme.dart';

/// Lightweight, offline-native Markdown renderer tailored to Ukweli's warm
/// editorial typography.
///
/// Renders headings (`#`, `##`, `###`), bullet lists (`-`, `*`, `•`), numbered
/// lists (`1.`), blockquotes (`>`), inline `**bold**`, `*italic*`, `` `code` ``,
/// and `[label](url)` links cleanly—including graceful handling of partial
/// Markdown during live token streaming.
class UkweliMarkdownText extends StatelessWidget {
  const UkweliMarkdownText(
    this.data, {
    super.key,
    this.baseStyle,
    this.showStreamingCursor = false,
    this.onTapLink,
  });

  final String data;
  final TextStyle? baseStyle;
  final bool showStreamingCursor;
  final ValueChanged<String>? onTapLink;

  /// Strips Markdown formatting characters for clean offline TTS voice readout.
  static String toPlainText(String raw) {
    return raw
        .replaceAllMapped(
          RegExp(r'\[([^\]]+)\]\(([^)]+)\)'),
          (m) => m.group(1) ?? '',
        )
        .replaceAll(RegExp(r'^\s{0,3}#{1,6}\s+', multiLine: true), '')
        .replaceAll(RegExp(r'^\s{0,3}>\s?', multiLine: true), '')
        .replaceAll(RegExp(r'^\s*[-*•]\s+', multiLine: true), '')
        .replaceAllMapped(RegExp(r'\*\*([^*]+)\*\*'), (m) => m.group(1) ?? '')
        .replaceAllMapped(RegExp(r'__([^_]+)__'), (m) => m.group(1) ?? '')
        .replaceAllMapped(
          RegExp(r'(?<!\*)\*([^*]+)\*(?!\*)'),
          (m) => m.group(1) ?? '',
        )
        .replaceAllMapped(RegExp(r'`([^`]+)`'), (m) => m.group(1) ?? '')
        .replaceAll(RegExp(r'\n{3,}'), '\n\n')
        .trim();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final style = baseStyle ??
        theme.textTheme.bodyLarge ??
        const TextStyle(fontSize: 15, height: 1.55);

    final blocks = _parseBlocks(data);
    if (blocks.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < blocks.length; i++) ...[
          _buildBlock(
            context,
            blocks[i],
            style: style,
            colors: colors,
            theme: theme,
            appendCursor: showStreamingCursor && i == blocks.length - 1,
          ),
          if (i < blocks.length - 1)
            SizedBox(
              height: _spacingAfter(blocks[i], blocks[i + 1]),
            ),
        ],
      ],
    );
  }

  double _spacingAfter(_MdBlock current, _MdBlock next) {
    if (current is _MdHeadingBlock) return 6;
    if ((current is _MdBulletBlock && next is _MdBulletBlock) ||
        (current is _MdNumberedBlock && next is _MdNumberedBlock)) {
      return 6;
    }
    return 10;
  }

  Widget _buildBlock(
    BuildContext context,
    _MdBlock block, {
    required TextStyle style,
    required ColorScheme colors,
    required ThemeData theme,
    required bool appendCursor,
  }) {
    final cursorSpan = appendCursor
        ? TextSpan(
            text: ' ▍',
            style: style.copyWith(color: colors.primary),
          )
        : null;

    switch (block) {
      case _MdHeadingBlock(:final level, :final text):
        final headingStyle = (level <= 2
                ? theme.textTheme.titleMedium
                : theme.textTheme.titleSmall)
            ?.copyWith(
          fontWeight: FontWeight.w700,
          color: colors.onSurface,
        );
        return Text.rich(
          TextSpan(
            style: headingStyle ?? style.copyWith(fontWeight: FontWeight.w700),
            children: [
              ..._parseInline(text, headingStyle ?? style, colors, onTapLink),
              ?cursorSpan,
            ],
          ),
        );

      case _MdBulletBlock(:final text, :final indentLevel):
        return Padding(
          padding: EdgeInsets.only(left: indentLevel > 0 ? 16 : 2),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 7, right: 9),
                child: Container(
                  width: indentLevel > 0 ? 5 : 6,
                  height: indentLevel > 0 ? 5 : 6,
                  decoration: BoxDecoration(
                    color: indentLevel > 0
                        ? colors.onSurfaceVariant
                        : colors.primary,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    style: style,
                    children: [
                      ..._parseInline(text, style, colors, onTapLink),
                      ?cursorSpan,
                    ],
                  ),
                ),
              ),
            ],
          ),
        );

      case _MdNumberedBlock(:final number, :final text):
        return Padding(
          padding: const EdgeInsets.only(left: 2),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 24,
                child: Text(
                  '$number.',
                  style: style.copyWith(
                    fontWeight: FontWeight.w700,
                    color: colors.primary,
                  ),
                ),
              ),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    style: style,
                    children: [
                      ..._parseInline(text, style, colors, onTapLink),
                      ?cursorSpan,
                    ],
                  ),
                ),
              ),
            ],
          ),
        );

      case _MdQuoteBlock(:final text):
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(
            horizontal: UkweliSpacing.md,
            vertical: UkweliSpacing.sm,
          ),
          decoration: BoxDecoration(
            color: colors.surfaceContainer.withValues(alpha: 0.7),
            borderRadius: const BorderRadius.only(
              topRight: Radius.circular(10),
              bottomRight: Radius.circular(10),
            ),
            border: Border(
              left: BorderSide(
                color: colors.primary.withValues(alpha: 0.65),
                width: 3,
              ),
            ),
          ),
          child: Text.rich(
            TextSpan(
              style: style.copyWith(
                fontStyle: FontStyle.italic,
                color: colors.onSurfaceVariant,
              ),
              children: [
                ..._parseInline(text, style, colors, onTapLink),
                ?cursorSpan,
              ],
            ),
          ),
        );

      case _MdParagraphBlock(:final text):
        return Text.rich(
          TextSpan(
            style: style,
            children: [
              ..._parseInline(text, style, colors, onTapLink),
              ?cursorSpan,
            ],
          ),
        );
    }
  }

  static List<_MdBlock> _parseBlocks(String raw) {
    final normalized = raw.replaceAll('\r\n', '\n').trim();
    if (normalized.isEmpty) return const [];

    final lines = normalized.split('\n');
    final blocks = <_MdBlock>[];
    final paragraphBuffer = <String>[];

    void flushParagraph() {
      if (paragraphBuffer.isEmpty) return;
      final joined = paragraphBuffer.join(' ').trim();
      if (joined.isNotEmpty) {
        blocks.add(_MdParagraphBlock(joined));
      }
      paragraphBuffer.clear();
    }

    final headingRe = RegExp(r'^\s{0,3}(#{1,6})\s+(.+)$');
    final bulletRe = RegExp(r'^(\s*)[-*•]\s+(.+)$');
    final numberedRe = RegExp(r'^\s*(\d+)[.)]\s+(.+)$');
    final quoteRe = RegExp(r'^\s{0,3}>\s?(.*)$');
    final dividerRe = RegExp(r'^\s*([-*_])\1{2,}\s*$');

    for (final line in lines) {
      final trimmed = line.trim();
      if (trimmed.isEmpty || dividerRe.hasMatch(trimmed)) {
        flushParagraph();
        continue;
      }

      final headingMatch = headingRe.firstMatch(line);
      if (headingMatch != null) {
        flushParagraph();
        blocks.add(
          _MdHeadingBlock(
            level: headingMatch.group(1)!.length,
            text: headingMatch.group(2)!.trim(),
          ),
        );
        continue;
      }

      final bulletMatch = bulletRe.firstMatch(line);
      if (bulletMatch != null) {
        flushParagraph();
        final leadingSpaces = bulletMatch.group(1)?.length ?? 0;
        blocks.add(
          _MdBulletBlock(
            text: bulletMatch.group(2)!.trim(),
            indentLevel: leadingSpaces >= 2 ? 1 : 0,
          ),
        );
        continue;
      }

      final numberedMatch = numberedRe.firstMatch(line);
      if (numberedMatch != null) {
        flushParagraph();
        blocks.add(
          _MdNumberedBlock(
            number: numberedMatch.group(1)!,
            text: numberedMatch.group(2)!.trim(),
          ),
        );
        continue;
      }

      final quoteMatch = quoteRe.firstMatch(line);
      if (quoteMatch != null) {
        flushParagraph();
        final qText = quoteMatch.group(1)!.trim();
        if (qText.isNotEmpty) {
          blocks.add(_MdQuoteBlock(qText));
        }
        continue;
      }

      paragraphBuffer.add(trimmed);
    }

    flushParagraph();
    return blocks;
  }

  static final RegExp _inlineTokenRe = RegExp(
    r'\*\*([^*]+)\*\*|'
    r'__([^_]+)__|'
    r'`([^`]+)`|'
    r'\[([^\]]+)\]\((https?://[^)]+)\)|'
    r'(https?://[^\s<>\]\)]+)|'
    r'(?<!\*)\*([^*\n]+)\*(?!\*)',
  );

  /// Formats a raw URL cleanly as a readable domain label (e.g. `monitor.co.ug`).
  static String compactUrlLabel(String rawUrl) {
    final uri = Uri.tryParse(rawUrl.trim());
    if (uri == null || uri.host.isEmpty) return rawUrl.trim();
    return uri.host.replaceFirst(RegExp(r'^www\.'), '');
  }

  static List<InlineSpan> _parseInline(
    String text,
    TextStyle base,
    ColorScheme colors,
    ValueChanged<String>? onTapLink,
  ) {
    final spans = <InlineSpan>[];
    var cursor = 0;

    for (final match in _inlineTokenRe.allMatches(text)) {
      if (match.start > cursor) {
        spans.add(TextSpan(text: text.substring(cursor, match.start)));
      }

      final bold1 = match.group(1);
      final bold2 = match.group(2);
      final code = match.group(3);
      final linkLabel = match.group(4);
      final linkUrl = match.group(5);
      final bareUrlRaw = match.group(6);
      final italic = match.group(7);

      if (bold1 != null || bold2 != null) {
        spans.add(
          TextSpan(
            text: bold1 ?? bold2,
            style: base.copyWith(fontWeight: FontWeight.w700),
          ),
        );
      } else if (code != null) {
        spans.add(
          WidgetSpan(
            alignment: PlaceholderAlignment.baseline,
            baseline: TextBaseline.alphabetic,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              decoration: BoxDecoration(
                color: colors.surfaceContainer,
                borderRadius: BorderRadius.circular(5),
              ),
              child: Text(
                code,
                style: base.copyWith(
                  fontSize: (base.fontSize ?? 15) * 0.9,
                  fontWeight: FontWeight.w600,
                  color: colors.primary,
                ),
              ),
            ),
          ),
        );
      } else if (linkLabel != null && linkUrl != null) {
        spans.add(_buildLinkSpan(linkLabel, linkUrl, base, colors, onTapLink));
      } else if (bareUrlRaw != null) {
        // Strip trailing sentence punctuation from bare URLs.
        final trailingPunct = RegExp(r'[.,;:!?]+$').firstMatch(bareUrlRaw);
        final cleanUrl = trailingPunct != null
            ? bareUrlRaw.substring(0, trailingPunct.start)
            : bareUrlRaw;
        final suffix = trailingPunct?.group(0) ?? '';
        spans.add(
          _buildLinkSpan(
            compactUrlLabel(cleanUrl),
            cleanUrl,
            base,
            colors,
            onTapLink,
          ),
        );
        if (suffix.isNotEmpty) {
          spans.add(TextSpan(text: suffix));
        }
      } else if (italic != null) {
        spans.add(
          TextSpan(
            text: italic,
            style: base.copyWith(fontStyle: FontStyle.italic),
          ),
        );
      }

      cursor = match.end;
    }

    if (cursor < text.length) {
      // Gracefully hide a dangling unclosed `**` while streaming live tokens.
      final trailing = text.substring(cursor).replaceAll(RegExp(r'\*\*$'), '');
      if (trailing.isNotEmpty) {
        spans.add(TextSpan(text: trailing));
      }
    }

    return spans;
  }

  static InlineSpan _buildLinkSpan(
    String label,
    String url,
    TextStyle base,
    ColorScheme colors,
    ValueChanged<String>? onTapLink,
  ) {
    return WidgetSpan(
      alignment: PlaceholderAlignment.middle,
      child: GestureDetector(
        onTap: onTapLink == null ? null : () => onTapLink(url),
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 2),
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
          decoration: BoxDecoration(
            color: colors.primaryContainer.withValues(alpha: 0.65),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.link_rounded, size: 12, color: colors.primary),
              const SizedBox(width: 4),
              Text(
                label,
                style: base.copyWith(
                  fontSize: (base.fontSize ?? 14) * 0.85,
                  color: colors.primary,
                  fontWeight: FontWeight.w600,
                  height: 1.2,
                ),
              ),
              const SizedBox(width: 2),
              Icon(Icons.open_in_new_rounded, size: 11, color: colors.primary),
            ],
          ),
        ),
      ),
    );
  }
}

sealed class _MdBlock {
  const _MdBlock();
}

class _MdHeadingBlock extends _MdBlock {
  const _MdHeadingBlock({required this.level, required this.text});
  final int level;
  final String text;
}

class _MdBulletBlock extends _MdBlock {
  const _MdBulletBlock({required this.text, this.indentLevel = 0});
  final String text;
  final int indentLevel;
}

class _MdNumberedBlock extends _MdBlock {
  const _MdNumberedBlock({required this.number, required this.text});
  final String number;
  final String text;
}

class _MdQuoteBlock extends _MdBlock {
  const _MdQuoteBlock(this.text);
  final String text;
}

class _MdParagraphBlock extends _MdBlock {
  const _MdParagraphBlock(this.text);
  final String text;
}
