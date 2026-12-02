import 'package:equatable/equatable.dart';

import 'drive_attachment_reference.dart';
import 'drive_upload_request.dart';
import 'workplace_action_config.dart';
import 'workplace_theme.dart';

/// What a Drive intent asks for; one subtype per intent action.
sealed class WorkplaceIntentConfig with EquatableMixin {
  const WorkplaceIntentConfig();
}

/// The picker shape a PICK intent asks Drive for: which actions to offer and
/// how to render them.
final class WorkplacePickIntentConfig extends WorkplaceIntentConfig {
  final WorkplaceActionConfig addAsLink;

  /// Null hides the attachment button.
  final WorkplaceActionConfig? addAsAttachment;
  final WorkplaceTheme theme;

  const WorkplacePickIntentConfig({
    required this.addAsLink,
    this.addAsAttachment,
    required this.theme,
  });

  @override
  List<Object?> get props => [addAsLink, addAsAttachment, theme];
}

/// UPLOAD: Drive fetches [request] and stores it in the Mail folder.
final class WorkplaceUploadIntentConfig extends WorkplaceIntentConfig {
  final DriveUploadRequest request;

  const WorkplaceUploadIntentConfig(this.request);

  @override
  List<Object?> get props => [request];
}

/// LOOKUP: which of [references] already have a saved file.
final class WorkplaceLookupIntentConfig extends WorkplaceIntentConfig {
  final List<DriveAttachmentReference> references;

  const WorkplaceLookupIntentConfig(this.references);

  @override
  List<Object?> get props => [references];
}

/// MOVE: Drive's folder picker for files that are already in Drive.
final class WorkplaceMoveIntentConfig extends WorkplaceIntentConfig {
  final List<String> fileIds;
  final String? defaultDirId;
  final String? confirmLabel;
  final WorkplaceTheme? theme;

  const WorkplaceMoveIntentConfig({
    required this.fileIds,
    this.defaultDirId,
    this.confirmLabel,
    this.theme,
  });

  @override
  List<Object?> get props => [fileIds, defaultDirId, confirmLabel, theme];
}
