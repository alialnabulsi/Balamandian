import 'package:flutter/material.dart';

import '../../core/ui/feedback/content_state.dart';
import '../view_models/marketplace_view_model.dart';
import 'marketplace_load_more.dart';
import 'marketplace_loading_state.dart';
import 'marketplace_post_card.dart';

class MarketplaceUpdateFilters extends StatelessWidget {
  const MarketplaceUpdateFilters({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  final String? selected;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    children: [
      for (final (kind, label) in [
        (null, 'All updates'),
        ('news', 'News'),
        ('advertisement', 'Advertisements'),
      ])
        ChoiceChip(
          label: Text(label),
          selected: selected == kind,
          onSelected: (_) => onChanged(kind),
        ),
    ],
  );
}

class MarketplaceUpdateList extends StatelessWidget {
  const MarketplaceUpdateList({
    super.key,
    required this.state,
    required this.onOpen,
    required this.onLoad,
  });

  final MarketplaceState state;
  final ValueChanged<String> onOpen;
  final VoidCallback onLoad;

  @override
  Widget build(BuildContext context) {
    if (state.posts.isEmpty) {
      if (state.loadingMorePosts) return const MarketplaceLoadingState();
      if (state.error != null) return const SizedBox.shrink();
      return const ContentState(
        title: 'No updates',
        message: 'Business announcements and promotions appear here.',
        icon: Icons.campaign_outlined,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final post in state.posts)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: MarketplacePostCard(
              post: post,
              onOpen: () => onOpen(post.place.id),
            ),
          ),
        if (state.postPagination?.hasNextPage == true || state.loadingMorePosts)
          MarketplaceLoadMore(
            hasNext: state.postPagination?.hasNextPage ?? false,
            pending: state.loadingMorePosts,
            onPressed: onLoad,
            label: 'Load more updates',
          ),
      ],
    );
  }
}
