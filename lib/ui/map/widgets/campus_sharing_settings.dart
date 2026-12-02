import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../domain/models/campus/navigation_fix.dart';
import '../../core/ui/avatars/member_avatar.dart';
import '../view_models/campus_friends_view_model.dart';
import '../view_models/campus_map_view_model.dart';
import 'campus_location_status.dart';

class CampusSharingSettings extends StatefulWidget {
  const CampusSharingSettings({
    super.key,
    required this.model,
    required this.map,
    required this.onBack,
  });
  final CampusFriendsViewModel model;
  final CampusMapViewModel map;
  final VoidCallback onBack;

  @override
  State<CampusSharingSettings> createState() => _CampusSharingSettingsState();
}

class _CampusSharingSettingsState extends State<CampusSharingSettings> {
  static const labels = {
    'nobody': 'Nobody',
    'mutual': 'Mutual followers',
    'approved': 'Approved followers',
    'selected': 'Selected friends',
  };
  String _audience = 'nobody';
  int _minutes = 15;
  final _selected = <String>{};
  Future<List<CampusAudienceMember>>? _choices;
  Timer? _search;
  CampusFriendsViewModel get model => widget.model;

  void _pick(String? value) {
    if (value == null || model.busy) return;
    _search?.cancel();
    setState(() {
      _audience = value;
      _selected.clear();
      _choices = value == 'approved' || value == 'selected'
          ? model.audience('')
          : null;
    });
  }

  @override
  void dispose() {
    _search?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme, colors = theme.colorScheme;
    final sharing = model.sharing;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton(
            onPressed: widget.onBack,
            child: const Text('Campus Friends'),
          ),
        ),
        Text('Location sharing', style: text.titleLarge),
        const SizedBox(height: 8),
        const Text(
          'Share a nearby campus area while the Map is open. Friends see the area and the time of your last update.',
        ),
        if (sharing != null) ...[
          const SizedBox(height: 12),
          Text(
            'Sharing with ${labels[sharing.audience]?.toLowerCase()} until ${DateFormat.jm().format(sharing.expiresAt.toLocal())}.',
            style: text.titleSmall,
          ),
          OutlinedButton(
            onPressed: model.busy ? null : model.stop,
            child: const Text('Stop sharing'),
          ),
          ListenableBuilder(
            listenable: widget.map,
            builder: (context, _) {
              final map = widget.map;
              if (map.simulated) {
                return const Text('Location sharing pauses during simulation.');
              }
              if (map.locationAccess == LocationAccess.ready ||
                  map.locationAccess == LocationAccess.idle) {
                return TextButton(
                  onPressed: model.busy ? null : map.locate,
                  child: const Text('Update my location'),
                );
              }
              return CampusLocationStatus(
                access: map.locationAccess,
                onRetry: map.locate,
                onSettings: map.locationSettings,
              );
            },
          ),
        ] else ...[
          RadioGroup<String>(
            groupValue: _audience,
            onChanged: _pick,
            child: Column(
              children: [
                for (final entry in labels.entries)
                  RadioListTile<String>(
                    contentPadding: EdgeInsets.zero,
                    value: entry.key,
                    title: Text(entry.value),
                  ),
              ],
            ),
          ),
          if (_choices case final choices?) ...[
            TextField(
              key: ValueKey(_audience),
              decoration: const InputDecoration(
                labelText: 'Find followers',
                prefixIcon: Icon(Icons.search_rounded),
              ),
              onChanged: (query) {
                _search?.cancel();
                _search = Timer(
                  const Duration(milliseconds: 300),
                  () => setState(() => _choices = model.audience(query.trim())),
                );
              },
            ),
            FutureBuilder<List<CampusAudienceMember>>(
              future: choices,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return TextButton(
                    onPressed: () => _pick(_audience),
                    child: const Text('Retry loading followers'),
                  );
                }
                if (!snapshot.hasData) return const LinearProgressIndicator();
                final eligible = snapshot.data!.where(
                  (row) => _audience != 'selected' || row.mutual,
                );
                if (eligible.isEmpty) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Text('No matching followers.'),
                  );
                }
                return ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 204),
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (final row in eligible)
                        CheckboxListTile(
                          secondary: MemberAvatar(
                            identity: row.member,
                            loadAvatar: model.loadAvatar,
                            size: 32,
                          ),
                          contentPadding: EdgeInsets.zero,
                          title: Text(row.member.displayName),
                          value: _selected.contains(row.member.id),
                          onChanged: model.busy
                              ? null
                              : (value) => setState(() {
                                  if (value == true && _selected.length < 30) {
                                    _selected.add(row.member.id);
                                  }
                                  if (value == false) {
                                    _selected.remove(row.member.id);
                                  }
                                }),
                        ),
                    ],
                  ),
                );
              },
            ),
            Text('${_selected.length} selected'),
          ],
          if (_audience != 'nobody') ...[
            const SizedBox(height: 12),
            Text('Share for', style: text.titleSmall),
            Wrap(
              spacing: 8,
              children: [
                for (final (value, label) in [
                  (15, '15 minutes'),
                  (60, '1 hour'),
                  (480, '8 hours'),
                ])
                  ChoiceChip(
                    label: Text(label),
                    selected: _minutes == value,
                    selectedColor: colors.primary,
                    checkmarkColor: colors.onPrimary,
                    labelStyle: _minutes == value
                        ? text.labelLarge?.copyWith(color: colors.onPrimary)
                        : null,
                    onSelected: model.busy
                        ? null
                        : (_) => setState(() => _minutes = value),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: model.busy || (_choices != null && _selected.isEmpty)
                  ? null
                  : () async {
                      if (await model.start(_audience, _selected, _minutes) &&
                          mounted) {
                        await widget.map.locate();
                      }
                    },
              child: const Text('Start sharing'),
            ),
          ],
        ],
        if (model.busy) const LinearProgressIndicator(),
      ],
    );
  }
}
