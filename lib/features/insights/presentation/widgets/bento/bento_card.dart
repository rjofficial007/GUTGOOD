part of 'bento_widgets.dart';

/// Bento card surface presentation components.

/// A single bento tile. Mirrors `.bento-card` in the mock: a tinted gradient
/// surface, a semantic tag pill, a title, optional body copy, and an
/// optional hairline footer row.
class BentoCard extends StatelessWidget {
  const BentoCard({
    super.key,
    required this.title,
    this.tone = BentoTone.white,
    this.spanTwo = false,
    this.tag,
    this.tagIcon,
    this.badge,
    this.body,
    this.media,
    this.emphasis,
    this.footLeft,
    this.footRight,
    this.onTap,
    this.extra,
    this.minHeight,
  });

  final BentoTone tone;

  /// Spans both grid columns (`.bento-card.span-2`).
  final bool spanTwo;
  final String? tag;

  /// Emoji rendered before the tag text, matching the mock's search marker.
  final String? tagIcon;

  /// Right-aligned counter or short status in the tag row.
  final String? badge;
  final String title;
  final String? body;
  final Widget? media;

  /// A large stat figure shown between the tag row and the title.
  final Widget? emphasis;
  final String? footLeft;
  final String? footRight;
  final VoidCallback? onTap;

  /// Slot for bespoke content (a CTA button, a mini food grid, …).
  final Widget? extra;
  final double? minHeight;

  @override
  Widget build(BuildContext context) {
    final t = context.bentoTheme;
    final p = t.bento(tone);

    return _CardSurface(
      palette: p,
      radius: BentoMetrics.radius.w,
      shadowColor: p.shadowTint.withValues(alpha: tone == BentoTone.white ? 0.03 : 0.06),
      shadowBlur: (tone == BentoTone.white ? 8 : 12).w,
      shadowOffset: Offset(0, (tone == BentoTone.white ? 2.0 : 4.0).w),
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.all(BentoMetrics.padding.w),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: minHeight == null ? 0 : minHeight!.w),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (tag != null || badge != null) _tagRow(p),
              if (emphasis != null)
                Padding(
                  padding: EdgeInsets.only(top: 8.w),
                  child: emphasis!,
                ),
              if (media != null || body != null) ...[
                Gap.h8,
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (body != null || media == null)
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _title(t),
                            if (body != null) ...[Gap.h4, _body(t)],
                          ],
                        ),
                      )
                    else
                      Expanded(child: _title(t)),
                    if (media != null) ...[Gap.w10, media!],
                  ],
                ),
              ] else ...[
                Gap.h8,
                _title(t),
                if (body != null) ...[Gap.h4, _body(t)],
              ],
              if (extra != null)
                Padding(
                  padding: EdgeInsets.only(top: 12.w),
                  child: extra!,
                ),
              if (footLeft != null || footRight != null) _footer(t, p),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tagRow(BentoPalette p) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      // Both sides are Flexible so a long tag plus a long badge can never
      // overflow the tile. Loose fit leaves free space, so spaceBetween still
      // pins the badge to the right edge.
      if (tag != null)
        Flexible(
          child: BentoTag(tone: tone, label: tag!, icon: tagIcon),
        ),
      if (badge != null) ...[
        Gap.w8,
        Flexible(
          child: Text(
            badge!,
            softWrap: true,
            textAlign: TextAlign.end,
            style: AppTextStyles.resolve(
                  AppTextRole.caption,
                  display: false,
                  weight: AppTextWeight.semibold,
                  height: 1.2,
                )
                .copyWith(
                  color: p.tagForeground,
                ),
          ),
        ),
      ],
    ],
  );

  Widget _title(InsightBentoTheme t) {
    final role = spanTwo ? AppTextRole.title3 : AppTextRole.subheadline;
    return Text(
      title,
      style: AppTextStyles.resolve(
        role,
        display: false,
        weight: AppTextWeight.semibold,
        height: 1.25,
      ).copyWith(color: t.textPrimary),
    );
  }

  Widget _body(InsightBentoTheme t) => Text(
    body!,
    style: AppTextStyles.resolve(
          AppTextRole.subheadline,
          display: false,
          weight: AppTextWeight.regular,
          height: 1.4,
        )
        .copyWith(
          color: t.textSecondary,
        ),
  );

  Widget _footer(InsightBentoTheme t, BentoPalette p) => Container(
    margin: EdgeInsets.only(top: 10.w),
    padding: EdgeInsets.only(top: 8.w),
    decoration: BoxDecoration(
      border: Border(top: BorderSide(color: t.textPrimary.withValues(alpha: 0.05))),
    ),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        if (footLeft != null)
          Expanded(
            child: Text(
              footLeft!,
              softWrap: true,
              style: AppTextStyles.resolve(
                    AppTextRole.footnote,
                    display: false,
                    weight: AppTextWeight.semibold,
                    height: 1.2,
                  )
                  .copyWith(
                    color: p.footForeground,
                  ),
            ),
          ),
        if (footRight != null) ...[
          Gap.w8,
          // Flexible width allows right-side metadata to wrap at large sizes.
          Flexible(
            child: Text(
              footRight!,
              softWrap: true,
              style: AppTextStyles.resolve(
                    AppTextRole.footnote,
                    display: false,
                    weight: AppTextWeight.semibold,
                    height: 1.2,
                  )
                  .copyWith(
                    color: p.footForeground,
                  ),
            ),
          ),
        ],
      ],
    ),
  );
}

