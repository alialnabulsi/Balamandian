import 'dart:async';

import '../../core/ui/navigation/app_motion.dart';

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/ui/loading/inline_progress.dart';
import '../../../domain/models/academic.dart';
import '../../community/widgets/community_actions.dart';
import '../../core/ui/feedback/content_state.dart';
import '../view_models/academic_model.dart';
import '../../core/ui/navigation/app_screen_header.dart';
import 'conversation_photo_picker.dart';
import 'messaging_inbox.dart';
import 'messaging_scope.dart';

class StudyRoomEditor extends StatefulWidget {
  const StudyRoomEditor({super.key});
  @override
  State<StudyRoomEditor> createState() => _StudyRoomEditorState();
}

class _StudyRoomEditorState extends State<StudyRoomEditor> {
  late final model = AcademicModel(
    MessagingScope.of(context, listen: false).session.repository,
  );
  late Future<bool> capability = model.canCreate();
  final title = TextEditingController();
  final description = TextEditingController();
  final form = GlobalKey<FormState>();
  final id = AcademicModel.newId();
  AcademicCourse? course;
  Uint8List? photo;
  String? image, type;
  bool busy = false, picking = false;
  double? progress;

  Future<void> selectCourse() async {
    final result = await showModalBottomSheet<AcademicCourse>(
      context: context,
      isScrollControlled: true,
      sheetAnimationStyle: accessibleOverlayMotion(context),
      useSafeArea: true,
      builder: (_) => AcademicCoursePicker(model: model),
    );
    if (mounted && result != null) setState(() => course = result);
  }

  Future<void> pickPhoto() async {
    if (picking) return;
    setState(() => picking = true);
    await communityCommand(context, () async {
      final selected = await pickConversationPhoto();
      if (mounted && selected != null) {
        setState(() {
          photo = selected.bytes;
          type = selected.mime;
          image = null;
        });
      }
    });
    if (mounted) setState(() => picking = false);
  }

  Future<void> submit() async {
    if (busy || picking || !form.currentState!.validate()) return;
    final selection = course;
    if (selection == null) {
      communityFeedback(context, 'Select a course first.');
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => busy = true);
    await communityCommand(context, () async {
      if (photo != null && image == null) {
        image = (await model.repository.media.upload(photo!, type!, (value) {
          if (mounted) setState(() => progress = value);
        })).id;
      }
      await model.create(id, selection, title.text, description.text, image);
      if (mounted) context.pushReplacement('/messages/$id');
    });
    if (mounted) {
      setState(() {
        busy = false;
        progress = null;
      });
    }
  }

  @override
  void dispose() {
    title.dispose();
    description.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: colors.surface,
      appBar: const AppScreenHeader(title: 'New study room'),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: FutureBuilder<bool>(
              future: capability,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return ContentState(
                    title: 'Could not check room creation access',
                    message: 'Try again to continue.',
                    onRetry: () =>
                        setState(() => capability = model.canCreate()),
                  );
                }
                if (snapshot.data != true) {
                  return const ContentState(
                    title: 'Study room creation is for students',
                    message:
                        'You can still find and join open rooms in Messages.',
                    icon: Icons.school_outlined,
                  );
                }
                return Form(
                  key: form,
                  child: ListView(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                    children: [
                      ConversationPhotoPicker(
                        subject: 'room',
                        icon: Icons.menu_book_outlined,
                        photo: photo,
                        loading: picking,
                        onPressed: busy || picking ? null : pickPhoto,
                      ),
                      const SizedBox(height: 24),
                      OutlinedButton.icon(
                        icon: const Icon(Icons.school_outlined),
                        onPressed: busy ? null : selectCourse,
                        label: Text(
                          course == null
                              ? 'Select a university course'
                              : '${course!.code} · ${course!.name}',
                        ),
                      ),
                      const SizedBox(height: 15),
                      TextFormField(
                        controller: title,
                        textCapitalization: TextCapitalization.words,
                        textInputAction: TextInputAction.next,
                        enabled: !busy,
                        maxLength: 80,
                        decoration: const InputDecoration(
                          labelText: 'Room name',
                        ),
                        validator: (value) => (value?.trim().length ?? 0) < 2
                            ? 'Enter a room name.'
                            : null,
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: description,
                        textCapitalization: TextCapitalization.sentences,
                        enabled: !busy,
                        maxLength: 420,
                        minLines: 2,
                        maxLines: 4,
                        decoration: const InputDecoration(
                          labelText: 'Description',
                        ),
                      ),
                      if (progress != null)
                        InlineProgress(
                          'Uploading room photo…',
                          value: progress,
                        ),
                      const SizedBox(height: 14),
                      FilledButton(
                        onPressed: busy || picking ? null : submit,
                        child: Text(
                          busy ? 'Creating room…' : 'Create study room',
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Balamandian members can find and join open study rooms.',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodySmall
                            ?.copyWith(color: colors.onSurfaceVariant),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class AcademicCoursePicker extends StatefulWidget {
  const AcademicCoursePicker({super.key, required this.model});
  final AcademicModel model;
  @override
  State<AcademicCoursePicker> createState() => _AcademicCoursePickerState();
}

class _AcademicCoursePickerState extends State<AcademicCoursePicker> {
  late final listing = widget.model.courses();
  final search = TextEditingController();
  @override
  void initState() {
    super.initState();
    unawaited(listing.load());
  }

  @override
  void dispose() {
    search.dispose();
    listing.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: FractionallySizedBox(
      heightFactor: .86,
      child: Column(
        children: [
          const SizedBox(height: 16),
          Text(
            'University courses',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: MessagingSearch(
              controller: search,
              label: 'Search courses or departments',
              onChanged: listing.search,
            ),
          ),
          Expanded(
            child: ListenableBuilder(
              listenable: listing,
              builder: (context, _) => ListView(
                children: [
                  if (listing.loading && listing.items.isEmpty)
                    const MessagingSkeleton(),
                  if (listing.error != null)
                    ContentState(
                      title: 'Catalog unavailable',
                      message: listing.error.toString(),
                      onRetry: listing.load,
                      compact: true,
                    ),
                  if (!listing.loading &&
                      listing.error == null &&
                      listing.items.isEmpty)
                    const ContentState(
                      title: 'No matching courses',
                      message: 'Try a course code, name or department.',
                      compact: true,
                    ),
                  for (final course in listing.items)
                    ListTile(
                      leading: const Icon(Icons.menu_book_outlined),
                      title: Text('${course.code} · ${course.name}'),
                      subtitle: course.department.isEmpty
                          ? null
                          : Text(course.department),
                      onTap: () => Navigator.pop(context, course),
                    ),
                  if (listing.next != null)
                    TextButton(
                      onPressed: listing.loadingMore
                          ? null
                          : () => listing.load(more: true),
                      child: const Text('Show more courses'),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
