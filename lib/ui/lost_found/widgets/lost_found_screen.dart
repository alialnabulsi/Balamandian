import 'report_choice_button.dart';
import '../../core/themes/app_tokens.dart';
import '../../tools/widgets/tool_scoped_dialog.dart';

import 'package:flutter/material.dart';

import '../../core/ui/loading/inline_progress.dart';

import '../../../data/repositories/auth_repository.dart';
import '../../../data/repositories/profile_repository.dart';
import '../../../data/repositories/lost_found_repository.dart';
import '../../../data/services/note_file_service.dart';
import '../../tools/view_models/tool_session.dart';
import '../../tools/widgets/tool_access_panel.dart';
import '../../tools/widgets/tool_frame.dart';
import '../../core/ui/feedback/content_state.dart';
import '../view_models/lost_found_view_model.dart';
import 'report_form.dart';
import 'report_tile.dart';
import 'report_details.dart';

class LostFoundScreen extends StatefulWidget {
  const LostFoundScreen({
    super.key,
    required this.auth,
    required this.profiles,
    required this.repository,
    required this.files,
  });
  final AuthRepository auth;
  final ProfileRepository profiles;
  final LostFoundRepository repository;
  final NoteFileService files;
  @override
  State<LostFoundScreen> createState() => _LostFoundScreenState();
}

class _LostFoundScreenState extends State<LostFoundScreen> {
  late final session = ToolSession(
    auth: widget.auth,
    profiles: widget.profiles,
    cancelPending: widget.repository.cancelPending,
  );
  late final model = LostFoundViewModel(session, widget.repository);
  bool mine = false;
  @override
  void dispose() {
    model.dispose();
    session.dispose();
    super.dispose();
  }

  Future<void> create(String type) async {
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => ReportForm(
        type: type,
        repository: widget.repository,
        files: widget.files,
        session: session,
      ),
    );
    if (result == true) {
      setState(() => mine = true);
      await model.load();
    }
  }

  Future<void> details(String id) async {
    final e = session.epoch;
    try {
      final r = await model.read(id);
      if (!mounted || r == null) return;
      await showDialog<void>(
        context: context,
        builder: (_) => ToolScopedDialog(
          session: session,
          child: ReportDetails(
            report: r,
            repository: widget.repository,
            files: widget.files,
          ),
        ),
      );
    } catch (_) {
      if (mounted && e == session.epoch) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Unable to read report. Please refresh and retry.'),
          ),
        );
      }
    }
  }

  Future<void> withdraw(String id) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Withdraw this report?'),
        content: const Text(
          'It will leave the active OSA queue. Your report history will be retained.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Withdraw'),
          ),
        ],
      ),
    );
    if (yes == true) await model.withdraw(id);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([model, session]),
    builder: (context, _) {
      return PopScope(
        canPop: !mine,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && mine) setState(() => mine = false);
        },
        child: ToolFrame(
          title: mine ? 'My reports' : 'Lost & Found',
          maxWidth: 640,
          onBack: mine ? () => setState(() => mine = false) : null,
          actions: [
            if (mine)
              IconButton(
                tooltip: 'Refresh reports',
                onPressed: model.loading || model.busy ? null : model.load,
                icon: const Icon(Icons.refresh_rounded),
              ),
          ],
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppTokens.gutter,
              16,
              AppTokens.gutter,
              24,
            ),
            children: [
              if (session.access != ToolAccess.eligible)
                ToolAccessPanel(session: session, title: 'Lost & Found')
              else if (mine) ...[
                if (model.loading)
                  const InlineProgress('Loading your reports…'),
                if (model.error != null)
                  ContentState(
                    title: 'Reports unavailable',
                    message: model.error!,
                    onRetry: model.load,
                  ),
                if (!model.loading &&
                    model.error == null &&
                    model.reports.isEmpty)
                  const ContentState(
                    title: 'No reports yet',
                    message:
                        'Your submitted reports and their status appear here.',
                    icon: Icons.history_rounded,
                  ),
                for (final report in model.reports)
                  ReportTile(
                    report: report,
                    busy: model.busy,
                    onOpen: () => details(report.id),
                    onWithdraw: () => withdraw(report.id),
                  ),
              ] else ...[
                ReportChoiceButton(
                  label: 'Create lost report',
                  subtitle: 'Report something you lost on campus',
                  icon: Icons.search_rounded,
                  onPressed: () => create('lost'),
                ),
                ReportChoiceButton(
                  label: 'Create found report',
                  subtitle: 'Report an item you found on campus',
                  icon: Icons.inventory_2_outlined,
                  onPressed: () => create('found'),
                ),
                const Divider(height: 24),
                ReportChoiceButton(
                  label: 'My reports',
                  subtitle: 'Track the status of your reports',
                  icon: Icons.history_rounded,
                  onPressed: () => setState(() => mine = true),
                ),
              ],
            ],
          ),
        ),
      );
    },
  );
}
