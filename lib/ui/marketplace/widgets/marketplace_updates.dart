import 'package:flutter/material.dart';

import '../../core/ui/feedback/content_state.dart';
import '../../core/ui/loading/inline_progress.dart';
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
    runSpacing: 4,
    children: [
      for (final (kind, label) in [
        (null, 'All updates'),
        ('news', 'News'),
        ('advertisement', 'Advertisements'),
      ])
        ChoiceChip(
          label: Text(label),
          avatar: Icon(switch (kind) {
            'news' => Icons.newspaper_outlined,
            'advertisement' => Icons.local_offer_outlined,
            _ => Icons.view_list_outlined,
          }, size: 17),
          showCheckmark: false,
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
      return ContentState(
        title: switch (state.postType) {
          'news' => 'No news updates',
          'advertisement' => 'No advertisements',
          _ => 'No updates',
        },
        message: 'Check back for new updates from Marketplace businesses.',
        icon: Icons.campaign_outlined,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final post in state.posts)
          Padding(
            key: ValueKey(post.id),
            padding: const EdgeInsets.only(bottom: 12),
            child: MarketplacePostCard(
              post: post,
              onOpen: () => onOpen(post.place.id),
            ),
          ),
        if (state.loadingMorePosts && state.postPagination == null)
          const InlineProgress('Updating results…')
        else if (state.postPagination?.hasNextPage == true ||
            state.loadingMorePosts)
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
