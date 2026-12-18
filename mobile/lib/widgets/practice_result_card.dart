import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../l10n/app_text.dart';
import '../models/practice_result.dart';
import 'glass_card.dart';
import 'icon_badge.dart';
import 'motion.dart';

/// Shown after a practice answer is graded: right/wrong (green or red glow), the
/// correct answer, the explanation, points and an Urdu/English encouragement.
class PracticeResultCard extends StatelessWidget {
  const PracticeResultCard({super.key, required this.result});

  final PracticeResult result;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final AppText t = AppText.of(context);
    final GlassPalette p = context.palette;
    final bool correct = result.isCorrect;
    final Color color = correct ? p.success : p.error;

    return Appear(
      child: GlassCard(
        key: const ValueKey<String>('result-card'),
        tint: color,
        borderColor: color,
        glowColor: color,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                IconBadge(
                  key: ValueKey<String>(
                    correct ? 'result-correct' : 'result-wrong',
                  ),
                  icon: correct ? Icons.check_rounded : Icons.close_rounded,
                  color: color,
                  size: 40,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    correct ? t.rightAnswer : t.wrongAnswer,
                    style: text.titleLarge.weight(
                      FontWeight.w700,
                      color: color,
                    ),
                  ),
                ),
                PointsPill(points: result.pointsEarned),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              stripEmoji(result.encouragement),
              style: text.titleSmall.weight(FontWeight.w600),
            ),
            if (result.streak >= 2) ...<Widget>[
              const SizedBox(height: 4),
              IconLabel(
                icon: Icons.local_fire_department_rounded,
                label: t.streak(result.streak),
                color: p.secondary,
                style: text.bodyMedium.weight(FontWeight.w600),
              ),
            ],
            if (result.alreadySolved && correct) ...<Widget>[
              const SizedBox(height: 4),
              Text(t.alreadySolved, style: text.bodySmall),
            ],
            const Divider(height: 24),
            Text(t.correctAnswerLabel, style: text.labelLarge),
            const SizedBox(height: 2),
            Text(
              result.correctAnswer,
              key: const ValueKey<String>('correct-answer'),
              style: text.titleMedium.weight(FontWeight.w600, color: p.success),
            ),
            const SizedBox(height: 12),
            Text(t.explanation, style: text.labelLarge),
            const SizedBox(height: 2),
            Text(result.explanation, style: text.bodyMedium),
          ],
        ),
      ),
    );
  }
}

/// Amber glass pill: "+20 pts".
class PointsPill extends StatelessWidget {
  const PointsPill({super.key, required this.points});

  final int points;

  @override
  Widget build(BuildContext context) {
    return GlassPill(
      label: AppText.of(context).pointsPill(points),
      color: context.palette.secondary,
      icon: Icons.star_rounded,
      textKey: const ValueKey<String>('points-earned'),
    );
  }
}
