import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../domain/models/profile_models.dart';
import '../../core/ui/avatars/member_avatar.dart';
import '../../core/ui/avatars/app_avatar.dart';
import 'profile_badges.dart';
import 'account_information_group.dart';

class AccountInformationSheet extends StatelessWidget {
  const AccountInformationSheet({
    super.key,
    required this.profile,
    this.loadAvatar,
    this.academicSection,
  });
  final UserProfile profile;
  final Future<Uint8List> Function(String)? loadAvatar;
  final Widget? academicSection;
  @override
  Widget build(BuildContext context) {
    final account = profile.isSelf ? profile.account : null;
    final theme = Theme.of(context);
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * .86,
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'About this account',
                      style: theme.textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close account information',
                    onPressed: () => Navigator.maybePop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  loadAvatar == null
                      ? AppAvatar(name: profile.identity.displayName, size: 52)
                      : MemberAvatar(
                          identity: profile.identity,
                          loadAvatar: loadAvatar!,
                          size: 52,
                        ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      profile.identity.displayName,
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                ],
              ),
              const Divider(height: 32),
              AccountInformationRow(
                label: 'Username',
                value: '@${profile.identity.username}',
              ),
              const Divider(height: 24),
              AccountInformationRow(
                label: 'Institution',
                value: 'University of Balamand',
              ),
              const Divider(height: 24),
              AccountInformationRow(
                label: 'Verification',
                value: profile.identity.verified
                    ? 'Verified through SIS'
                    : 'Unverified',
              ),
              if (profile.identity.roles.isNotEmpty) ...[
                const Divider(height: 24),
                AccountInformationRow(
                  label: 'University roles',
                  value: profile.identity.roles
                      .map(InstitutionalBadge.label)
                      .join(', '),
                ),
              ],
              if (account != null) ...[
                const Divider(height: 24),
                AccountInformationRow(
                  label: 'Date joined',
                  value: DateFormat.yMMMd().format(account.createdAt.toLocal()),
                ),
                if (account.roles.contains('student') &&
                    academicSection != null) ...[
                  const Divider(height: 24),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.lock_outline_rounded),
                    title: const Text('My academic results'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => showModalBottomSheet<void>(
                      context: context,
                      useSafeArea: true,
                      showDragHandle: true,
                      isScrollControlled: true,
                      builder: (_) => SafeArea(
                        top: false,
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                          child: academicSection!,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}
