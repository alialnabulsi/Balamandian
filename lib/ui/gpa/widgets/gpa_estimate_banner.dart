import 'package:flutter/material.dart';

import '../../../domain/models/gpa_calculation.dart';

class GpaEstimateBanner extends StatelessWidget {
  const GpaEstimateBanner({super.key, required this.prediction});
  final GpaPrediction? prediction;
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final gpa = prediction?.equivalent ?? 0;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: scheme.primary,
        borderRadius: BorderRadius.circular(18),
      ),
      child: DefaultTextStyle.merge(
        style: TextStyle(color: scheme.onPrimary),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Estimated semester GPA'),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.end,
              spacing: 12,
              children: [
                Text(
                  gpa.toStringAsFixed(2),
                  style: Theme.of(context).textTheme.displayLarge?.copyWith(
                    color: scheme.onPrimary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.only(bottom: 8),
                  child: Text('out of 4.00'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Semantics(
              label: 'Estimated semester GPA progress',
              value: '${gpa.toStringAsFixed(2)} out of 4.00',
              child: ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: (gpa / 4).clamp(0.0, 1.0),
                  minHeight: 8,
                  color: scheme.onPrimary,
                  backgroundColor: scheme.onPrimary.withValues(alpha: .24),
                ),
              ),
            ),
            const SizedBox(height: 14),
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
}
