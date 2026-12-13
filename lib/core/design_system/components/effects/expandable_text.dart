import 'package:flutter/material.dart';
import 'package:postgram/core/motion/motion.dart';
import 'package:postgram/core/theme/design_tokens.dart';

bool _textExceedsMaxLines(
  BuildContext context,
  BoxConstraints constraints,
  InlineSpan text,
  int maxLines,
  TextAlign textAlign, {
  TextOverflow overflow = TextOverflow.ellipsis,
}) {
  final maxWidth = constraints.hasBoundedWidth
      ? constraints.maxWidth
      : MediaQuery.sizeOf(context).width;
  final painter = TextPainter(
    text: text,
    maxLines: maxLines > 0 ? maxLines : 1,
    textAlign: textAlign,
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
    locale: Localizations.maybeLocaleOf(context),
    ellipsis: overflow == TextOverflow.ellipsis ? '\u2026' : null,
  );
  painter.layout(maxWidth: maxWidth);
  final exceeds = painter.didExceedMaxLines;
  painter.dispose();
  return exceeds;
}

/// Expandable text widget with smooth height animation.
///
/// Shows truncated text with "Read more" link that expands on tap.
/// Supports custom max lines, animation, and RTL languages.
class ExpandableText extends StatefulWidget {
  const ExpandableText({
    super.key,
    required this.text,
    this.maxLines = 3,
    this.style,
    this.linkText = 'Read more',
    this.linkStyle,
    this.collapseText = 'Show less',
    this.collapseStyle,
    this.animationDuration = Motion.medium,
    this.animationCurve = Motion.standard,
    this.semanticsLabel,
    this.textAlign = TextAlign.start,
    this.textDirection,
    this.overflow = TextOverflow.ellipsis,
  });

  final String text;
  final int maxLines;
  final TextStyle? style;
  final String linkText;
  final TextStyle? linkStyle;
  final String collapseText;
  final TextStyle? collapseStyle;
  final Duration animationDuration;
  final Curve animationCurve;
  final String? semanticsLabel;
  final TextAlign textAlign;
  final TextDirection? textDirection;
  final TextOverflow overflow;

  @override
  State<ExpandableText> createState() => _ExpandableTextState();
}

class _ExpandableTextState extends State<ExpandableText> {
  bool _expanded = false;

  void _toggle() => setState(() => _expanded = !_expanded);

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textStyle =
        widget.style ??
        TextStyle(
          fontSize: DesignTokens.fontBody,
          color: palette.textPrimary,
          height: 1.5,
        );
    final linkStyle =
        widget.linkStyle ??
        TextStyle(
          color: palette.brand,
          fontSize: DesignTokens.fontBodySm,
          fontWeight: FontWeight.w600,
        );
    final collapseStyle =
        widget.collapseStyle ??
        TextStyle(
          color: palette.brand,
          fontSize: DesignTokens.fontBodySm,
          fontWeight: FontWeight.w600,
        );

    return LayoutBuilder(
      builder: (context, constraints) {
        final exceedsMaxLines = _textExceedsMaxLines(
          context,
          constraints,
          TextSpan(text: widget.text, style: textStyle),
          widget.maxLines,
          widget.textAlign,
          overflow: widget.overflow,
        );
        if (!exceedsMaxLines) {
          return Semantics(
            label: widget.semanticsLabel,
            child: Text(
              widget.text,
              style: textStyle,
              textAlign: widget.textAlign,
              textDirection: widget.textDirection,
            ),
          );
        }

        final duration = Motion.of(context, widget.animationDuration);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AnimatedSize(
              duration: duration,
              curve: widget.animationCurve,
              child: Semantics(
                label: widget.semanticsLabel,
                child: Text(
                  widget.text,
                  style: textStyle,
                  maxLines: _expanded
                      ? null
                      : (widget.maxLines > 0 ? widget.maxLines : 1),
                  overflow: _expanded ? TextOverflow.visible : widget.overflow,
                  textAlign: widget.textAlign,
                  textDirection: widget.textDirection,
                ),
              ),
            ),
            const SizedBox(height: 4),
            _ExpandableAction(
              label: _expanded ? widget.collapseText : widget.linkText,
              style: _expanded ? collapseStyle : linkStyle,
              duration: duration,
              expanded: _expanded,
              textAlign: widget.textAlign,
              onPressed: _toggle,
            ),
          ],
        );
      },
    );
  }
}

/// Expandable text with rich text support.
class ExpandableRichText extends StatelessWidget {
  const ExpandableRichText({
    super.key,
    required this.textSpan,
    this.maxLines = 3,
    this.linkText = 'Read more',
    this.linkStyle,
    this.collapseText = 'Show less',
    this.collapseStyle,
    this.animationDuration = Motion.medium,
    this.animationCurve = Motion.standard,
    this.textAlign = TextAlign.start,
    this.textDirection,
  });

  final TextSpan textSpan;
  final int maxLines;
  final String linkText;
  final TextStyle? linkStyle;
  final String collapseText;
  final TextStyle? collapseStyle;
  final Duration animationDuration;
  final Curve animationCurve;
  final TextAlign textAlign;
  final TextDirection? textDirection;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final duration = Motion.of(context, animationDuration);
    final linkStyle =
        this.linkStyle ??
        TextStyle(
          color: palette.brand,
          fontSize: DesignTokens.fontBodySm,
          fontWeight: FontWeight.w600,
        );
    final collapseStyle = this.collapseStyle ?? linkStyle;

    return _ExpandableTextLayout(
      text: textSpan,
      semanticsLabel: textSpan.toPlainText(),
      maxLines: maxLines,
      textAlign: textAlign,
      textDirection: textDirection,
      animationDuration: duration,
      animationCurve: animationCurve,
      onOverflow: (context, constraints) => _textExceedsMaxLines(
        context,
        constraints,
        textSpan,
        maxLines,
        textAlign,
      ),
      builder: (context, expanded, hasOverflow) => RichText(
        text: textSpan,
        maxLines: expanded ? null : (maxLines > 0 ? maxLines : 1),
        overflow: expanded ? TextOverflow.visible : TextOverflow.ellipsis,
        textAlign: textAlign,
        textDirection: textDirection,
      ),
      linkText: linkText,
      linkStyle: linkStyle,
      collapseText: collapseText,
      collapseStyle: collapseStyle,
    );
  }
}

/// Expandable text with custom expansion content.
class ExpandableTextWithContent extends StatelessWidget {
  const ExpandableTextWithContent({
    super.key,
    required this.collapsedText,
    required this.expandedText,
    this.maxLines = 3,
    this.style,
    this.linkText = 'Read more',
    this.linkStyle,
    this.collapseText = 'Show less',
    this.collapseStyle,
    this.animationDuration = Motion.medium,
    this.animationCurve = Motion.standard,
    this.textAlign = TextAlign.start,
    this.textDirection,
    this.expandedContent,
  });

  final String collapsedText;
  final String expandedText;
  final int maxLines;
  final TextStyle? style;
  final String linkText;
  final TextStyle? linkStyle;
  final String collapseText;
  final TextStyle? collapseStyle;
  final Duration animationDuration;
  final Curve animationCurve;
  final TextAlign textAlign;
  final TextDirection? textDirection;
  final Widget? expandedContent;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textStyle =
        style ??
        TextStyle(
          fontSize: DesignTokens.fontBody,
          color: palette.textPrimary,
          height: 1.5,
        );
    final linkStyle =
        this.linkStyle ??
        TextStyle(
          color: palette.brand,
          fontSize: DesignTokens.fontBodySm,
          fontWeight: FontWeight.w600,
        );
    final effectiveCollapseStyle = collapseStyle ?? linkStyle;

    return _ExpandableTextLayout(
      text: TextSpan(text: collapsedText, style: textStyle),
      semanticsLabel: collapsedText,
      maxLines: maxLines,
      textAlign: textAlign,
      textDirection: textDirection,
      animationDuration: Motion.of(context, animationDuration),
      animationCurve: animationCurve,
      onOverflow: (context, constraints) =>
          expandedText != collapsedText ||
          _textExceedsMaxLines(
            context,
            constraints,
            TextSpan(text: collapsedText, style: textStyle),
            maxLines,
            textAlign,
          ),
      builder: (context, expanded, hasOverflow) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            expanded ? expandedText : collapsedText,
            style: textStyle,
            maxLines: expanded ? null : (maxLines > 0 ? maxLines : 1),
            overflow: expanded ? TextOverflow.visible : TextOverflow.ellipsis,
            textAlign: textAlign,
            textDirection: textDirection,
          ),
          if (expandedContent != null && expanded) ...[
            const SizedBox(height: 8),
            expandedContent!,
          ],
        ],
      ),
      linkText: linkText,
      linkStyle: linkStyle,
      collapseText: collapseText,
      collapseStyle: effectiveCollapseStyle,
      alwaysShowAction: expandedContent != null,
    );
  }
}

class _ExpandableTextLayout extends StatefulWidget {
  const _ExpandableTextLayout({
    required this.text,
    required this.semanticsLabel,
    required this.maxLines,
    required this.textAlign,
    required this.textDirection,
    required this.animationDuration,
    required this.animationCurve,
    required this.onOverflow,
    required this.builder,
    required this.linkText,
    required this.linkStyle,
    required this.collapseText,
    required this.collapseStyle,
    this.alwaysShowAction = false,
  });

  final InlineSpan text;
  final String semanticsLabel;
  final int maxLines;
  final TextAlign textAlign;
  final TextDirection? textDirection;
  final Duration animationDuration;
  final Curve animationCurve;
  final bool Function(BuildContext, BoxConstraints) onOverflow;
  final Widget Function(BuildContext, bool, bool) builder;
  final String linkText;
  final TextStyle linkStyle;
  final String collapseText;
  final TextStyle collapseStyle;
  final bool alwaysShowAction;

  @override
  State<_ExpandableTextLayout> createState() => _ExpandableTextLayoutState();
}

class _ExpandableTextLayoutState extends State<_ExpandableTextLayout> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final hasOverflow = widget.onOverflow(context, constraints);
        final showAction = hasOverflow || widget.alwaysShowAction;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedSize(
              duration: widget.animationDuration,
              curve: widget.animationCurve,
              alignment: Alignment.topCenter,
              child: Semantics(
                label: widget.semanticsLabel,
                child: widget.builder(context, _expanded, hasOverflow),
              ),
            ),
            if (showAction) ...[
              const SizedBox(height: 4),
              _ExpandableAction(
                label: _expanded ? widget.collapseText : widget.linkText,
                style: _expanded ? widget.collapseStyle : widget.linkStyle,
                duration: widget.animationDuration,
                expanded: _expanded,
                textAlign: widget.textAlign,
                onPressed: () => setState(() => _expanded = !_expanded),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _ExpandableAction extends StatelessWidget {
  const _ExpandableAction({
    required this.label,
    required this.style,
    required this.duration,
    required this.expanded,
    required this.textAlign,
    required this.onPressed,
  });

  final String label;
  final TextStyle style;
  final Duration duration;
  final bool expanded;
  final TextAlign textAlign;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      expanded: expanded,
      label: label,
      child: TextButton(
        onPressed: onPressed,
        style: TextButton.styleFrom(
          minimumSize: const Size(0, 48),
          padding: EdgeInsets.zero,
          tapTargetSize: MaterialTapTargetSize.padded,
          alignment: AlignmentDirectional.centerStart,
        ),
        child: AnimatedSwitcher(
          duration: duration,
          transitionBuilder: (child, animation) => FadeTransition(
            opacity: animation,
            child: SizeTransition(
              sizeFactor: animation,
              axisAlignment: -1,
              child: child,
            ),
          ),
          child: Text(
            label,
            key: ValueKey(label),
            style: style,
            textAlign: textAlign,
          ),
        ),
      ),
    );
  }
}
