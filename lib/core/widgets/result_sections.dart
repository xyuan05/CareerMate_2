import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'app_card.dart';

/// Kind of result category; controls the indicator colour (Section 4.8.3).
enum ResultTone { positive, negative, info }

extension on ResultTone {
  Color get color => switch (this) {
    ResultTone.positive => AppColors.success,
    ResultTone.negative => AppColors.danger,
    ResultTone.info => AppColors.info,
  };

  IconData get icon => switch (this) {
    ResultTone.positive => Icons.thumb_up_alt_outlined,
    ResultTone.negative => Icons.trending_down_rounded,
    ResultTone.info => Icons.lightbulb_outline_rounded,
  };
}

/// A titled card with bullet items, used for strengths, weaknesses and suggestions
/// on every result screen so they share one layout.
class BulletSection extends StatelessWidget {
  const BulletSection({
    super.key,
    required this.title,
    required this.items,
    required this.tone,
    this.emptyText = 'None identified',
  });

  final String title;
  final List<String> items;
  final ResultTone tone;
  final String emptyText;

  @override
  Widget build(BuildContext context) {
    final color = tone.color;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionTitle(title: title, tone: tone),
          const SizedBox(height: 14),
          if (items.isEmpty)
            Text(
              emptyText,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: AppColors.textSecondary),
            )
          else
            ...items.map(
              (e) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.25),
                          shape: BoxShape.circle,
                          border: Border.all(color: color, width: 2),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(e, style: const TextStyle(height: 1.45)),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A titled card of tags, used for matched skills and skill gaps.
class TagSection extends StatelessWidget {
  const TagSection({
    super.key,
    required this.title,
    required this.items,
    required this.tone,
    this.emptyText = 'None identified',
  });

  final String title;
  final List<String> items;
  final ResultTone tone;
  final String emptyText;

  @override
  Widget build(BuildContext context) {
    final color = tone.color;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionTitle(title: title, tone: tone),
          const SizedBox(height: 14),
          if (items.isEmpty)
            Text(
              emptyText,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: AppColors.textSecondary),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: items
                  .map(
                    (e) => Chip(
                      label: Text(e),
                      backgroundColor: color.withValues(alpha: 0.10),
                      side: BorderSide(color: color.withValues(alpha: 0.22)),
                      labelStyle: TextStyle(
                        color: color,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  )
                  .toList(),
            ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, required this.tone});

  final String title;
  final ResultTone tone;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        IconBadge(icon: tone.icon, color: tone.color, size: 32),
        const SizedBox(width: 10),
        Expanded(
          child: Text(title, style: Theme.of(context).textTheme.titleSmall),
        ),
      ],
    );
  }
}

/// Spacing helper for result lists.
List<Widget> spaced(List<Widget> children, {double gap = 12}) => [
  for (var i = 0; i < children.length; i++) ...[
    if (i > 0) SizedBox(height: gap),
    children[i],
  ],
];
