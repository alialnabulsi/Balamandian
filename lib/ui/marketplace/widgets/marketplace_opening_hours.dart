import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../domain/models/marketplace_opening_hour.dart';

class MarketplaceOpeningHours extends StatelessWidget {
  const MarketplaceOpeningHours({
    super.key,
    required this.hours,
    required this.timezone,
  });
  final List<MarketplaceOpeningHour> hours;
  final String timezone;
  @override
  Widget build(BuildContext context) => ExpansionTile(
    tilePadding: EdgeInsets.zero,
    childrenPadding: const EdgeInsets.only(bottom: 8),
    leading: const Icon(Icons.schedule_outlined),
    title: const Text('Opening hours'),
    subtitle: Text(
      hours.isEmpty ? 'Hours unavailable' : 'Local time · $timezone',
    ),
    enabled: hours.isNotEmpty,
    children: [
      for (var day = 1; day <= 7; day++)
        if (hours.any((hour) => hour.dayOfWeek == day))
          ListTile(
            dense: true,
            contentPadding: const EdgeInsets.symmetric(horizontal: 8),
            title: Text(
              DateFormat.EEEE(Localizations.localeOf(context).toString())
                  .format(DateTime(2024, 1, day)),
            ),
            subtitle: Text(
              hours
                  .where((hour) => hour.dayOfWeek == day)
                  .map(
                    (hour) =>
                        '${hour.opensAt} – ${hour.closesAt}${hour.crossesMidnight ? ' (next day)' : ''}',
                  )
                  .join('\n'),
            ),
          ),
    ],
  );
}
