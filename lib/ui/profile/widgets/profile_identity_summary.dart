import 'package:flutter/material.dart';

import '../../../domain/models/profile_models.dart';
import 'profile_badges.dart';
import 'profile_tokens.dart';

class ProfileIdentitySummary extends StatelessWidget {
  const ProfileIdentitySummary({super.key, required this.identity});
  final PublicUserIdentity identity;
  @override
  Widget build(BuildContext context) => Wrap(
    crossAxisAlignment: WrapCrossAlignment.center,
    spacing: 2,
    children: [
      Padding(
        padding: const EdgeInsetsDirectional.only(end: 4),
        child: Text(
          identity.displayName,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            fontSize: ProfileTokens.nameFontSize,
            height: 1.2,
            fontWeight: FontWeight.w700,
            letterSpacing: -.5,
          ),
        ),
      ),
      if (identity.verified) const InstitutionalBadge(role: 'verified'),
      for (final role in identity.roles.toSet())
        if (role != 'verified') InstitutionalBadge(role: role),
    ],
  );
}
