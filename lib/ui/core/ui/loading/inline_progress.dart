import 'package:flutter/material.dart';

class InlineProgress extends StatelessWidget {
  const InlineProgress(this.label, {super.key, this.value});

  final String label;
  final double? value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Center(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          SizedBox.square(
            dimension: 16,
            child: ExcludeSemantics(
              child: CircularProgressIndicator(value: value, strokeWidth: 2),
            ),
          ),
          Flexible(
            child: Semantics(
              liveRegion: true,
              child: Text(
                label,
                style: Theme.of(context).textTheme.labelMedium,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
