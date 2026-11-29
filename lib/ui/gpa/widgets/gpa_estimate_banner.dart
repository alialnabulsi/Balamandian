import 'package:flutter/material.dart';

import '../../../domain/models/gpa_calculation.dart';

class GpaEstimateBanner extends StatelessWidget {
  const GpaEstimateBanner({super.key, required this.prediction});
  final GpaPrediction? prediction;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.primary,
      borderRadius: BorderRadius.circular(18),
    ),
    child: DefaultTextStyle.merge(
      style: TextStyle(color: Theme.of(context).colorScheme.onPrimary),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Estimated semester GPA'),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.end,
            spacing: 12,
            children: [
              Text(
                prediction?.equivalent.toStringAsFixed(2) ?? '—',
                style: Theme.of(context).textTheme.displayLarge?.copyWith(
                  color: Theme.of(context).colorScheme.onPrimary,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const Padding(
                padding: EdgeInsets.only(bottom: 8),
                child: Text('out of 4.00'),
              ),
            ],
          ),
          Text(
            prediction == null
                ? 'Enter course credits and grades to estimate your GPA.'
                : '${prediction!.countedCredits.toStringAsFixed(1)} credit hours counted',
          ),
        ],
      ),
    ),
  );
}
