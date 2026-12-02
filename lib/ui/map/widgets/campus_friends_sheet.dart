import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/ui/app_surface.dart';
import '../../core/ui/avatars/member_avatar.dart';
import '../../core/ui/buttons/app_icon_button.dart';
import '../view_models/campus_friends_view_model.dart';
import '../view_models/campus_map_view_model.dart';
import 'campus_endpoint_picker.dart';
import 'campus_sharing_settings.dart';

class CampusFriendsControl extends StatelessWidget {
  const CampusFriendsControl({super.key, required this.map});
  final CampusMapViewModel map;

  @override
  Widget build(BuildContext context) => AppSurface(
    padding: const EdgeInsets.all(2),
    child: ListenableBuilder(
      listenable: map.friends!,
      builder: (context, _) => AppIconButton(
        tooltip: 'Campus Friends',
        icon: map.friends!.sharing == null
            ? Icons.people_outline_rounded
            : Icons.people_alt_rounded,
        onPressed: () => CampusFriendsSheet.show(context, map),
      ),
    ),
  );
}

class CampusFriendsSheet extends StatefulWidget {
  const CampusFriendsSheet({super.key, required this.map, this.placeId});
  final CampusMapViewModel map;
  final String? placeId;

  static Future<void> show(
    BuildContext context,
    CampusMapViewModel map, {
    String? placeId,
  }) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => CampusFriendsSheet(map: map, placeId: placeId),
  );

  @override
  State<CampusFriendsSheet> createState() => _CampusFriendsSheetState();
}

class _CampusFriendsSheetState extends State<CampusFriendsSheet> {
  late final CampusFriendsViewModel model = widget.map.friends!;
  String? _selected;
  bool _settings = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) model.watchList(true);
    });
  }

  @override
  void dispose() {
    model.watchList(false);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: model,
    builder: (context, _) {
      final friends = model.friends.where(
        (friend) => widget.placeId == null || friend.placeId == widget.placeId,
      );
      final friend =
          friends
              .where((friend) => friend.identity.id == _selected)
              .firstOrNull ??
          (widget.placeId != null && friends.length == 1
              ? friends.single
              : null);
      final keyboard = MediaQuery.viewInsetsOf(context).bottom;
      return SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.only(bottom: keyboard),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: (MediaQuery.sizeOf(context).height - keyboard) * .76,
            ),
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              children: [
                if (model.error case final error?) ...[
                  Text(
                    error,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                  TextButton(
                    onPressed: model.refresh,
                    child: const Text('Retry'),
                  ),
                ],
                if (_settings)
                  CampusSharingSettings(
                    model: model,
                    map: widget.map,
                    onBack: () => setState(() => _settings = false),
                  )
                else if (friend != null)
                  CampusFriendDetails(
                    map: widget.map,
                    friend: friend,
                    onBack: _selected == null
                        ? null
                        : () => setState(() => _selected = null),
                  )
                else ...[
                  Text(
                    'Campus Friends',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Show friends on map'),
                    value: model.showMarkers,
                    onChanged: model.markers,
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.visibility_outlined),
                    title: const Text('Location sharing'),
                    subtitle: Text(
                      model.sharing == null
                          ? 'Off'
                          : 'Until ${DateFormat.jm().format(model.sharing!.expiresAt.toLocal())}',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => setState(() => _settings = true),
                  ),
                  const Divider(),
                  if (!model.initialized) const LinearProgressIndicator(),
                  if (model.initialized &&
                      friends.isEmpty &&
                      model.error == null)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Text(
                        'No friends are sharing their campus location with you.',
                      ),
                    ),
                  for (final friend in friends)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: MemberAvatar(
                        identity: friend.identity,
                        loadAvatar: model.loadAvatar,
                      ),
                      title: Text(friend.identity.displayName),
                      subtitle: Text(
                        widget.map.data?.destinations[friend.placeId]?.name ??
                            'Campus',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () =>
                          setState(() => _selected = friend.identity.id),
                    ),
                ],
              ],
            ),
          ),
        ),
      );
    },
  );
}

class CampusFriendDetails extends StatelessWidget {
  const CampusFriendDetails({
    super.key,
    required this.map,
    required this.friend,
    this.onBack,
  });
  final CampusMapViewModel map;
  final CampusFriend friend;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final place = map.data?.destinations[friend.placeId];
    final model = map.friends!;
    final router = GoRouter.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (onBack != null)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              onPressed: onBack,
              child: const Text('All friends'),
            ),
          ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: MemberAvatar(
            identity: friend.identity,
            loadAvatar: model.loadAvatar,
            size: 48,
          ),
          title: Text(
            friend.identity.displayName,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          subtitle: Text(
            '${place?.name ?? 'Campus'} area\nUpdated ${DateFormat.jm().format(friend.updatedAt.toLocal())}',
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            OutlinedButton(
              onPressed: () {
                Navigator.pop(context);
                router.push('/members/${friend.identity.id}');
              },
              child: const Text('View profile'),
            ),
            OutlinedButton(
              onPressed: () async {
                final id = await model.repository
                    .direct(friend.identity.id)
                    .catchError((Object _) => '');
                if (!context.mounted) return;
                if (id.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('This conversation is unavailable.'),
                    ),
                  );
                  return;
                }
                Navigator.pop(context);
                unawaited(router.push('/messages/$id'));
              },
              child: const Text('Message'),
            ),
            if (place != null &&
                map.data!.routingAvailable &&
                place.entranceIds.any(
                  (id) => map.data!.entrances[id]?.restricted == false,
                ))
              OutlinedButton(
                onPressed: () {
                  Navigator.pop(context);
                  unawaited(
                    map.openPlace(
                      place.id,
                      directionsRequested: true,
                      gps: true,
                    ),
                  );
                },
                child: const Text('Directions'),
              ),
            FilledButton.icon(
              icon: const Icon(Icons.event_available_outlined),
              label: const Text('Meet up'),
              onPressed: () async {
                final choice = await showModalBottomSheet<CampusEndpointChoice>(
                  context: context,
                  useSafeArea: true,
                  isScrollControlled: true,
                  showDragHandle: true,
                  builder: (_) => CampusEndpointPicker(
                    origin: false,
                    search: map.routePlaces,
                    placeReference: map.placeReference,
                  ),
                );
                if (!context.mounted || choice?.place == null) return;
                Navigator.pop(context);
                unawaited(
                  router.push(
                    '/messages/campus/${choice!.place!.id}?meetup=1&peer=${friend.identity.id}',
                  ),
                );
              },
            ),
          ],
        ),
      ],
    );
  }
}
