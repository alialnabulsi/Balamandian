import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../domain/models/community.dart';
import '../../community/view_models/community_composer_model.dart';

Future<({Uint8List bytes, String mime})?> pickConversationPhoto() async {
  final file = await ImagePicker().pickImage(
    source: ImageSource.gallery,
    maxWidth: 1600,
    maxHeight: 1600,
    imageQuality: 85,
    requestFullMetadata: false,
  );
  if (file == null) return null;
  if (await file.length() > 8000000) {
    throw const CommunityFailure('Choose a photo smaller than 8 MB.');
  }
  final bytes = await file.readAsBytes();
  final mime = CommunityComposerModel.imageType(bytes);
  if (mime == null) {
    throw const CommunityFailure('Choose a JPEG, PNG or WebP photo.');
  }
  return (bytes: bytes, mime: mime);
}

class ConversationPhotoPicker extends StatelessWidget {
  const ConversationPhotoPicker({
    super.key,
    required this.subject,
    required this.icon,
    required this.photo,
    required this.onPressed,
    this.loading = false,
  });

  final String subject;
  final IconData icon;
  final Uint8List? photo;
  final VoidCallback? onPressed;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final label = '${photo == null ? 'Add' : 'Change'} $subject photo';
    return Center(
      child: Tooltip(
        message: label,
        excludeFromSemantics: true,
        child: Semantics(
          label: label,
          button: true,
          enabled: onPressed != null,
          onTap: onPressed,
          child: ExcludeSemantics(
            child: Stack(
              alignment: AlignmentDirectional.bottomEnd,
              children: [
                Material(
                  color: colors.primaryContainer,
                  shape: const CircleBorder(),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: onPressed,
                    child: SizedBox.square(
                      dimension: 96,
                      child: loading
                          ? const Center(child: CircularProgressIndicator())
                          : photo != null
                          ? Image.memory(
                              photo!,
                              fit: BoxFit.cover,
                              cacheWidth: 384,
                            )
                          : Icon(
                              icon,
                              size: 34,
                              color: colors.onPrimaryContainer,
                            ),
                    ),
                  ),
                ),
                IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: colors.primary,
                      border: Border.all(color: colors.surface, width: 2),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(5),
                      child: Icon(Icons.add, size: 17, color: colors.onPrimary),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
