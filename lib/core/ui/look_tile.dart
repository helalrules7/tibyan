import 'package:flutter/material.dart';

import '../theme/interface_style.dart';
import '../theme/ornaments.dart';
import 'look_kit.dart';

/// A card of the look: an emblem in the style's medallion (a star in
/// مخطوطة, a filled tile in هندسي, an arch in ليلي ذهبي), the style's
/// ornament fading from the corner, the title and, when given, what it
/// holds, over a soft shadow. The settings' sections and the home's
/// sections share it; the home's put the name beside the emblem
/// ([beside]).
class LookTile extends StatelessWidget {
  const LookTile({
    super.key,
    required this.icon,
    required this.title,
    required this.onTap,
    this.hint,
    this.hintLines = 2,
    this.large = false,
    this.k = 1,
    this.titleK,
    this.fill = true,
    this.minHeight,
    this.beside = false,
    this.inkKey,
  });

  final IconData icon;
  final String title;
  final String? hint;

  /// Lines kept for [hint], so every card's title sits on the same line.
  final int hintLines;
  final VoidCallback onTap;

  /// Larger text (elderly mode).
  final bool large;

  /// Scales the emblem and the title (wider windows).
  final double k;

  /// Scales the title alone, when it should be larger than [k] makes it.
  final double? titleK;

  /// Fills the height it is given (a grid cell), the title at the bottom;
  /// otherwise as tall as its content.
  final bool fill;

  /// At least this tall, the title at the bottom (cards in rows that size
  /// to their tallest, as on the home).
  final double? minHeight;

  /// The name beside the emblem, both centred in the card's height.
  final bool beside;

  /// The key of the tappable area (tests find the card by it).
  final Key? inkKey;

  @override
  Widget build(BuildContext context) {
    final look = context.look;
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    final radius = BorderRadius.circular(look.radius);
    final Widget emblem = switch (look.style) {
      InterfaceStyle.makhtuta => SizedBox.square(
        dimension: 48 * k,
        child: CustomPaint(
          painter: StarPainter(look.frame, look.gold),
          child: Icon(icon, size: 22 * k, color: look.onFrame),
        ),
      ),
      InterfaceStyle.handasi => Container(
        width: 46 * k,
        height: 46 * k,
        decoration: BoxDecoration(
          color: look.control,
          borderRadius: BorderRadius.circular(13 * k),
        ),
        child: Icon(icon, size: 24 * k, color: look.onControl),
      ),
      InterfaceStyle.layli => SizedBox(
        width: 40 * k,
        height: 50 * k,
        child: CustomPaint(
          painter: ArchBorder(look.gold, spring: .5, inset: 2),
          child: Padding(
            padding: EdgeInsets.only(top: 12 * k),
            child: Icon(icon, size: 22 * k, color: look.goldText),
          ),
        ),
      ),
    };
    final ornament = switch (look.style) {
      InterfaceStyle.makhtuta => StarPainter(
        look.gold.withValues(alpha: .08),
        look.gold.withValues(alpha: .35),
      ),
      InterfaceStyle.handasi => GirihPainter(
        look.accent.withValues(alpha: look.night ? .22 : .16),
        cell: 26,
      ),
      InterfaceStyle.layli => StarPainter(
        Colors.transparent,
        look.gold.withValues(alpha: .35),
      ),
    };
    final hint = this.hint;
    final hintSize = large ? 14.0 : 12.0;
    final titleText = Text(
      title,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontFamily: arabic ? look.headFont : null,
        fontWeight: arabic && look.headFont != null ? null : FontWeight.w700,
        fontSize:
            ((large ? 20 : 16) + (arabic && look.headFont != null ? 2 : 0)) *
            (titleK ?? k),
        height: 1.25,
        color: look.ink,
      ),
    );
    final Widget body = beside
        ? Row(
            children: [
              emblem,
              SizedBox(width: 10 * k),
              Expanded(child: titleText),
            ],
          )
        : Column(
            mainAxisSize: fill ? MainAxisSize.max : MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              emblem,
              if (minHeight != null) SizedBox(height: 10 * k),
              if (fill) const Spacer() else SizedBox(height: 14 * k),
              titleText,
              if (hint != null) ...[
                const SizedBox(height: 2),
                SizedBox(
                  height:
                      MediaQuery.textScalerOf(context).scale(hintSize) *
                      1.35 *
                      hintLines,
                  child: Align(
                    alignment: AlignmentDirectional.topStart,
                    child: Text(
                      hint,
                      maxLines: hintLines,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: hintSize,
                        height: 1.35,
                        color: look.sub,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          );
    return Semantics(
      button: true,
      label: hint == null ? title : '$title، $hint',
      excludeSemantics: true,
      onTap: onTap,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: minHeight ?? 0),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: radius,
            boxShadow: look.cardShadows,
          ),
          child: Material(
            color: look.surface,
            shape: RoundedRectangleBorder(
              borderRadius: radius,
              side: BorderSide(
                color: look.isMakhtuta ? look.gold : look.line,
                width: look.isMakhtuta ? 1.4 : 1,
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              key: inkKey,
              onTap: onTap,
              child: Stack(
                alignment: beside
                    ? AlignmentDirectional.centerStart
                    : AlignmentDirectional.topStart,
                children: [
                  PositionedDirectional(
                    top: -26,
                    end: -26,
                    width: 96,
                    height: 96,
                    child: ExcludeSemantics(
                      // The pattern fades out from the corner.
                      child: ShaderMask(
                        blendMode: BlendMode.dstIn,
                        shaderCallback: (rect) => const RadialGradient(
                          colors: [Colors.white, Colors.transparent],
                          stops: [.45, 1],
                        ).createShader(rect),
                        child: ClipRect(child: CustomPaint(painter: ornament)),
                      ),
                    ),
                  ),
                  if (look.isMakhtuta)
                    const PositionedDirectional(
                      start: 0,
                      end: 0,
                      bottom: 0,
                      child: ExcludeSemantics(child: TazhibBand(height: 6)),
                    ),
                  Padding(
                    padding: beside
                        ? EdgeInsets.all(10 * k)
                        : EdgeInsets.fromLTRB(14 * k, 14 * k, 14 * k, 12 * k),
                    child: body,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
