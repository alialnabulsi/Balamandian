import 'package:flutter/widgets.dart';

import '../../../data/repositories/marketplace_repository.dart';

class MarketplaceImageAccess extends InheritedWidget {
  const MarketplaceImageAccess({
    super.key,
    required this.repository,
    required super.child,
  });

  final MarketplaceRepository repository;

  static MarketplaceImageRefresher? maybeOf(BuildContext context) {
    final repository = context
        .dependOnInheritedWidgetOfExactType<MarketplaceImageAccess>()
        ?.repository;
    return repository is MarketplaceImageRefresher
        ? repository as MarketplaceImageRefresher
        : null;
  }

  @override
  bool updateShouldNotify(MarketplaceImageAccess oldWidget) =>
      repository != oldWidget.repository;
}
