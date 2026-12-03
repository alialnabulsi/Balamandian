import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollDirection;

import '../../../domain/models/ai_conversation.dart';
import '../view_models/ai_assistant_view_model.dart';
import 'ai_header.dart';
import 'ai_message.dart';
import 'ai_markdown.dart';

class AiTimeline extends StatefulWidget {
  const AiTimeline({
    super.key,
    required this.model,
    required this.turns,
    required this.onCitation,
    required this.onLink,
    required this.onReading,
  });

  final AiAssistantViewModel model;
  final List<AiTurn> turns;
  final ValueChanged<AiCitation> onCitation;
  final ValueChanged<Uri> onLink;
  final ValueChanged<bool> onReading;

  @override
  State<AiTimeline> createState() => _AiTimelineState();
}

class _AiTimelineState extends State<AiTimeline> {
  final _controller = ScrollController();
  final _center = GlobalKey();
  bool _following = true;
  bool _queued = false;
  bool _jumping = false;
  bool _showJump = false;
  bool _reading = false;
  ScrollDirection _direction = ScrollDirection.idle;
  int? _pivot;

  @override
  void initState() {
    super.initState();
    _pivot = widget.turns.firstOrNull?.number;
    _scheduleFollow();
  }

  @override
  void didUpdateWidget(covariant AiTimeline oldWidget) {
    super.didUpdateWidget(oldWidget);
    _pivot ??= widget.turns.firstOrNull?.number;
    _scheduleFollow();
  }

  void _scheduleFollow() {
    if (_queued) return;
    _queued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _queued = false;
      if (!mounted || !_controller.hasClients) return;
      if (_following) {
        final pos = _controller.position;
        if (pos.extentAfter > 1) {
          _jumping = true;
          _controller.jumpTo(pos.maxScrollExtent);
          _jumping = false;
        }
      }
      final position = _controller.position;
      final show = !_following && position.extentAfter > 12;
      if (show != _showJump) setState(() => _showJump = show);
      final reading = show && position.extentBefore > 2;
      if (reading != _reading) {
        _reading = reading;
        widget.onReading(reading);
      }
    });
  }

  bool _onScroll(ScrollNotification notification) {
    if (notification.depth != 0 || _jumping) return false;
    if (notification is UserScrollNotification) {
      _direction = notification.direction;
      if (_direction == ScrollDirection.forward) _following = false;
      _scheduleFollow();
    }
    if (notification is ScrollUpdateNotification ||
        notification is ScrollEndNotification) {
      final delta = notification is ScrollUpdateNotification
          ? notification.scrollDelta ?? 0
          : 0;
      if (delta < 0) _following = false;
      if ((_direction == ScrollDirection.reverse || delta > 0) &&
          notification.metrics.extentAfter <= 2) {
        _following = true;
      }
      _scheduleFollow();
    }
    return false;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final model = widget.model;
    final turns = widget.turns;
    final run = model.run;
    final target = run?.ids?.user ?? run?.regenerateUserId;
    final older = turns
        .where((t) => _pivot != null && t.number < _pivot!)
        .toList()
        .reversed
        .toList();
    final recent = turns
        .where((t) => _pivot == null || t.number >= _pivot!)
        .toList();
    final detached = run != null && !turns.any((turn) => turn.userId == target);
    final status = model.generationNotice;
    return Column(
      children: [
        Expanded(
          child: NotificationListener<ScrollMetricsNotification>(
            onNotification: (notification) {
              if (notification.depth == 0) _scheduleFollow();
              return false;
            },
            child: NotificationListener<ScrollNotification>(
              onNotification: _onScroll,
              child: CustomScrollView(
                controller: _controller,
                center: _center,
                slivers: [
                  SliverList.builder(
                    itemCount: older.length + (model.hasOlder ? 1 : 0),
                    itemBuilder: (context, index) => index < older.length
                        ? _turn(older[index], null, latest: false)
                        : Center(
                            child: TextButton(
                              onPressed: model.loadingOlder
                                  ? null
                                  : model.older,
                              child: Text(
                                model.loadingOlder
                                    ? 'Loading earlier messages…'
                                    : 'Load earlier messages',
                              ),
                            ),
                          ),
                  ),
                  SliverList.builder(
                    key: _center,
                    itemCount:
                        recent.length +
                        (detached ? 1 : 0) +
                        (status == null ? 0 : 1),
                    itemBuilder: (context, index) {
                      if (index < recent.length) {
                        final turn = recent[index];
                        return _turn(
                          turn,
                          target == turn.userId ? run : null,
                          latest: turn.userId == turns.last.userId,
                        );
                      }
                      if (detached && index == recent.length) {
                        return _TurnLayout(
                          question: run.question,
                          answer: _pending(run),
                        );
                      }
                      return Padding(
                        padding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
                        child: Semantics(
                          liveRegion: true,
                          child: Text(
                            status!,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
        AiReadingControl(
          visible: _showJump,
          alignment: Alignment.bottomCenter,
          child: IconButton.filledTonal(
            tooltip: 'Scroll to latest message',
            onPressed: () {
              _following = true;
              _scheduleFollow();
              setState(() => _showJump = false);
            },
            icon: const Icon(Icons.arrow_downward_rounded),
          ),
        ),
      ],
    );
  }

  Widget _pending(AiRun run) => AiPendingAnswer(
    run: run,
    onRecover: widget.model.recover,
    onStop: widget.model.stop,
    onRetryDelivery: widget.model.retryDelivery,
  );

  Widget _turn(AiTurn turn, AiRun? run, {required bool latest}) {
    final model = widget.model;
    final answer = turn.answer;
    final canRegenerate = latest && model.run == null;
    final previous = turn.latest;
    return _TurnLayout(
      key: ValueKey(turn.userId),
      question: turn.question,
      answer: run != null
          ? _pending(run)
          : previous?.body != null && previous?.status != AiStatus.completed
          ? _UnavailableAnswer(
              cancelled: previous?.status == AiStatus.cancelled,
              partial: previous?.body,
              onRegenerate: canRegenerate ? model.regenerate : null,
            )
          : answer != null
          ? AiAnswer(
              answer: answer,
              onCitation: widget.onCitation,
              onLink: widget.onLink,
              vote: model.vote(answer.id),
              savingVote: model.voting(answer.id),
              onFeedback: (vote) => model.feedback(answer.id, vote),
              onRegenerate: canRegenerate ? model.regenerate : null,
            )
          : _UnavailableAnswer(
              cancelled: previous?.status == AiStatus.cancelled,
              onRegenerate: canRegenerate ? model.regenerate : null,
            ),
    );
  }
}

class _TurnLayout extends StatelessWidget {
  const _TurnLayout({super.key, required this.question, required this.answer});

  final String? question;
  final Widget answer;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 18,
      children: [if (question case final text?) AiQuestion(text), answer],
    ),
  );
}

class _UnavailableAnswer extends StatelessWidget {
  const _UnavailableAnswer({
    required this.cancelled,
    this.partial,
    this.onRegenerate,
  });

  final bool cancelled;
  final String? partial;
  final VoidCallback? onRegenerate;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (partial case final text?) AiMarkdown(body: text, provisional: true),
      Text(
        partial != null
            ? 'Incomplete answer'
            : cancelled
            ? 'Generation stopped.'
            : 'No answer was saved.',
      ),
      if (onRegenerate != null)
        TextButton.icon(
          onPressed: onRegenerate,
          icon: const Icon(Icons.refresh_rounded),
          label: const Text('Regenerate answer'),
        ),
    ],
  );
}
