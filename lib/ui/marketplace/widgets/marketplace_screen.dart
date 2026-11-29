import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../data/repositories/marketplace_repository.dart';
import '../../core/ui/navigation/app_motion.dart';
import '../../core/ui/feedback/content_state.dart';
import '../view_models/marketplace_view_model.dart';
import 'marketplace_filter_sheet.dart';
import 'marketplace_search_field.dart';
import 'marketplace_place_card.dart';
import 'marketplace_updates.dart';
import 'marketplace_loading_state.dart';
import 'marketplace_empty_state.dart';
import 'marketplace_error_state.dart';
import 'marketplace_feedback.dart';
import 'marketplace_load_more.dart';
import 'marketplace_tokens.dart';

class MarketplaceScreen extends StatefulWidget {
  const MarketplaceScreen({super.key, required this.repository});
  final MarketplaceRepository repository;
  @override
  State<MarketplaceScreen> createState() => _MarketplaceScreenState();
}

class _MarketplaceScreenState extends State<MarketplaceScreen> {
  late final MarketplaceViewModel _model = MarketplaceViewModel(
    repository: widget.repository,
  );
  final _search = TextEditingController();
  int _section = 0;
  @override
  void initState() {
    super.initState();
    unawaited(_model.initialize());
  }

  @override
  void dispose() {
    _search.dispose();
    _model.dispose();
    super.dispose();
  }

  Future<void> _open(String id) async {
    await context.push<void>('/market/$id');
    if (mounted) await _model.refresh();
  }

  void _filter() => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useRootNavigator: true,
    useSafeArea: true,
    showDragHandle: true,
    sheetAnimationStyle: accessibleOverlayMotion(context),
    builder: (_) => MarketplaceFilterSheet(
      categories: _model.state.categories,
      selected: _model.state.category,
      onSelected: (slug) => unawaited(_model.selectCategory(slug)),
    ),
  );
  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 3,
    child: ListenableBuilder(
      listenable: _model,
      builder: (context, _) {
        final state = _model.state;
        final category = state.categories
            .where((item) => item.slug == state.category)
            .firstOrNull;
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: MarketplaceTokens.maxWidth,
            ),
            child: Column(
              children: [
                TabBar(
                  onTap: (value) {
                    if (_section == value) return;
                    FocusManager.instance.primaryFocus?.unfocus();
                    setState(() => _section = value);
                    if (value != 1) unawaited(_model.showSaved(value == 2));
                  },
                  tabs: const [
                    Tab(text: 'Places'),
                    Tab(text: 'Updates'),
                    Tab(text: 'Saved'),
                  ],
                ),
                Expanded(
                  child: SectionFade(
                    selection: _section,
                    child: RefreshIndicator(
                      onRefresh: _model.refresh,
                      child: ListView(
                        key: PageStorageKey('marketplace-$_section'),
                        physics: const AlwaysScrollableScrollPhysics(),
                        keyboardDismissBehavior:
                            ScrollViewKeyboardDismissBehavior.onDrag,
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
                        children: [
                          if (_section == 1)
                            MarketplaceUpdateFilters(
                              selected: state.postType,
                              onChanged: _model.selectPostType,
                            )
                          else
                            MarketplaceSearchField(
                              controller: _search,
                              label: _section == 2
                                  ? 'Search saved places'
                                  : 'Search places',
                              onChanged: _model.setSearch,
                              onFilter: _filter,
                            ),
                          if (_section != 1 && category != null)
                            Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: InputChip(
                                label: Text(category.name),
                                onDeleted: () => _model.selectCategory(null),
                              ),
                            ),
                          const SizedBox(height: 12),
                          if (state.refreshing)
                            const LinearProgressIndicator(
                              semanticsLabel: 'Refreshing marketplace',
                            ),
                          if (state.error != null)
                            MarketplaceErrorState(
                              message: state.error!,
                              onRetry: _model.refresh,
                            ),
                          if (state.feedback != null)
                            MarketplaceFeedback(message: state.feedback!),
                          if (state.loading)
                            const MarketplaceLoadingState()
                          else if (_section == 1)
                            MarketplaceUpdateList(
                              state: state,
                              onOpen: _open,
                              onLoad: _model.loadMorePosts,
                            )
                          else if (state.loadingPlaces && state.places.isEmpty)
                            const MarketplaceLoadingState()
                          else if (state.places.isEmpty && state.error == null)
                            if (state.savedOnly &&
                                state.search.isEmpty &&
                                state.category == null)
                              const ContentState(
                                title: 'No saved places',
                                message: 'Use the bookmark on a place to save it here.',
                                icon: Icons.bookmark_border_rounded,
                              )
                            else
                              MarketplaceEmptyState(
                                search: state.search,
                                filtered: state.category != null,
                              )
                          else ...[
                            for (final place in state.places)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: MarketplacePlaceCard(
                                  place: place,
                                  favoritePending: state.pendingFavorites
                                      .contains(place.id),
                                  onFavorite: () =>
                                      _model.toggleFavorite(place),
                                  onOpen: () => _open(place.id),
                                ),
                              ),
                            if (state.placePagination?.hasNextPage == true ||
                                state.loadingMorePlaces)
                              MarketplaceLoadMore(
                                hasNext:
                                    state.placePagination?.hasNextPage ?? false,
                                pending: state.loadingMorePlaces,
                                onPressed: _model.loadMorePlaces,
                              ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}
