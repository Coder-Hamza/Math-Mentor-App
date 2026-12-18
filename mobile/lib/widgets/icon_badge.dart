import 'package:flutter/material.dart';

import '../core/theme.dart';

/// The app's own icon style, used everywhere an emoji or a plain avatar used to
/// be: a rounded-square glass tile tinted with [color], a thin glowing rim and
/// the icon painted with a light-to-[color] gradient.
///
/// [filled] gives the "hero" variant: the tile is filled with the accent
/// gradient and the icon is drawn in [GlassPalette.onAccent].
class IconBadge extends StatelessWidget {
  const IconBadge({
    super.key,
    required this.icon,
    this.color,
    this.size = 44,
    this.filled = false,
    this.glow = true,
  });

  final IconData icon;

  /// Tint of the tile and the icon; defaults to the accent colour.
  final Color? color;
  final double size;
  final bool filled;
  final bool glow;

  @override
  Widget build(BuildContext context) {
    final GlassPalette p = context.palette;
    final Color c = color ?? p.accent;
    final BorderRadius radius = BorderRadius.circular(size * 0.32);
    final double iconSize = size * 0.56;

    final Widget glyph = filled
        ? Icon(icon, size: iconSize, color: p.onAccent)
        : ShaderMask(
            blendMode: BlendMode.srcIn,
            shaderCallback: (Rect bounds) => LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: <Color>[Color.lerp(c, p.textPrimary, 0.35)!, c],
            ).createShader(Offset.zero & bounds.size),
            // srcIn keeps the gradient only where the glyph is; colour must be opaque.
            child: Icon(icon, size: iconSize, color: Colors.white),
          );

    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: filled
            ? p.accentGradient
            : LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: <Color>[
                  c.withValues(alpha: 0.26),
                  c.withValues(alpha: 0.06),
                ],
              ),
        border: filled ? null : Border.all(color: c.withValues(alpha: 0.5)),
        // BlurStyle.outer: a normal shadow would grey the translucent tile.
        boxShadow: glow
            ? <BoxShadow>[
                BoxShadow(
                  color: (filled ? p.accent : c).withValues(alpha: 0.35),
                  blurRadius: size * 0.35,
                  blurStyle: BlurStyle.outer,
                ),
              ]
            : null,
      ),
      child: glyph,
    );
  }
}

/// A small icon in front of a text, both in [color] (e.g. "[fire] Streak: 3").
class IconLabel extends StatelessWidget {
  const IconLabel({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
    this.style,
    this.textKey,
  });

  final IconData icon;
  final String label;
  final Color color;
  final TextStyle? style;
  final Key? textKey;

  @override
  Widget build(BuildContext context) {
    final TextStyle s = (style ?? DefaultTextStyle.of(context).style).copyWith(
      color: color,
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Icon(icon, size: (s.fontSize ?? 14) * 1.25, color: color),
        const SizedBox(width: 6),
        Flexible(
          child: Text(label, key: textKey, style: s),
        ),
      ],
    );
  }
}

/// One distinct icon per syllabus unit (Sindh Board HSC-I), so each unit card
/// is recognisable at a glance instead of showing a bare number.
IconData unitIcon(int unitNumber) => switch (unitNumber) {
  1 => Icons.track_changes_rounded, // complex numbers: the Argand plane
  2 => Icons.grid_view_rounded, // matrices & determinants
  3 => Icons.north_east_rounded, // vectors
  4 => Icons.trending_up_rounded, // sequences & series
  5 => Icons.functions_rounded, // miscellaneous series (sigma)
  6 => Icons.casino_rounded, // permutation, combination & probability
  7 => Icons.change_history_rounded, // induction & binomial (Pascal's triangle)
  8 => Icons.show_chart_rounded, // functions & graphs
  9 => Icons.polyline_rounded, // linear programming (feasible region)
  10 => Icons.architecture_rounded, // trigonometric identities (angles)
  11 => Icons.landscape_rounded, // application of trigonometry (heights)
  12 => Icons.waves_rounded, // graphs of trig functions
  _ => Icons.calculate_rounded,
};

/// Removes emoji (and the variation selector) from server text, so old servers
/// that still append emoji to messages look the same as new ones.
String stripEmoji(String text) => text
    .replaceAll(
      RegExp(
        '[\u{1F000}-\u{1FFFF}\u{2600}-\u{27BF}\u{2B00}-\u{2BFF}\u{FE0F}]',
        unicode: true,
      ),
      '',
    )
    .trim();
