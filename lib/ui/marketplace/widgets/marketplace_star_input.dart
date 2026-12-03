import 'package:flutter/material.dart';

import '../../core/ui/loading/inline_progress.dart';

class MarketplaceStarInput extends StatelessWidget {
  const MarketplaceStarInput({
    super.key,
    required this.rating,
    required this.pending,
    required this.onRate,
    required this.onRemove,
  });
  final int? rating;
  final bool pending;
  final ValueChanged<int> onRate;
  final VoidCallback onRemove;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          Expanded(
            child: Text(
              'Your rating',
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          if (rating != null)
            PopupMenuButton<bool>(
              tooltip: 'Rating options',
              enabled: !pending,
              onSelected: (_) => onRemove(),
              itemBuilder: (_) => const [
                PopupMenuItem(value: true, child: Text('Remove my rating')),
              ],
            ),
        ],
      ),
      Wrap(
        children: [
          for (var value = 1; value <= 5; value++)
            IconButton(
              tooltip: 'Rate $value out of 5 stars',
              onPressed: pending ? null : () => onRate(value),
              style: IconButton.styleFrom(
                minimumSize: const Size.square(48),
                foregroundColor: Theme.of(context).colorScheme.primary,
              ),
              icon: Icon(
                value <= (rating ?? 0)
                    ? Icons.star_rounded
                    : Icons.star_border_rounded,
                size: 30,
              ),
            ),
        ],
      ),
      if (pending) const InlineProgress('Saving your rating…'),
    ],
  );
}
