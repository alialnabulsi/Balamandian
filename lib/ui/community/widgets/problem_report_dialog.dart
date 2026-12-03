import 'package:flutter/material.dart';

class ProblemReportDialog extends StatefulWidget {
  const ProblemReportDialog({super.key});

  @override
  State<ProblemReportDialog> createState() => _ProblemReportDialogState();
}

class _ProblemReportDialogState extends State<ProblemReportDialog> {
  final _form = GlobalKey<FormState>();

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Report a Problem'),
    scrollable: true,
    content: Form(
      key: _form,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          const Text('Demo form. Reports entered here stay on this screen.'),
          TextFormField(
            minLines: 3,
            maxLines: 5,
            maxLength: 1000,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'What happened?'),
            validator: (value) => (value?.trim().length ?? 0) < 10
                ? 'Describe the problem in at least 10 characters.'
                : null,
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(false),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () {
          if (_form.currentState!.validate()) Navigator.of(context).pop(true);
        },
        child: const Text('Submit demo report'),
      ),
    ],
  );
}
