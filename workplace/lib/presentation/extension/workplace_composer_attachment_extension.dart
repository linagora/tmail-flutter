import 'package:core/presentation/extensions/composer_attachment_plugin.dart';
import 'package:core/presentation/extensions/composer_toolbar_button_style.dart';
import 'package:core/presentation/resources/image_paths.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:workplace/data/model/workplace_enums.dart';
import 'package:workplace/data/model/workplace_intent_request.dart';
import 'package:workplace/domain/entity/workplace_action_config.dart';
import 'package:workplace/domain/entity/workplace_intent.dart';
import 'package:workplace/domain/entity/workplace_intent_config.dart';
import 'package:workplace/domain/entity/workplace_theme.dart';
import 'package:workplace/domain/repository/workplace_repository.dart';
import 'package:workplace/presentation/model/drive_pick_state.dart';
import 'package:workplace/presentation/model/drive_picker_session.dart';
import 'package:workplace/domain/usecase/create_drive_intent_call.dart';
import 'package:workplace/domain/usecase/create_drive_intent_interactor.dart';
import 'package:workplace/data/transport/workplace_access_mode_runner.dart';
import 'package:workplace/presentation/widget/drive_attachment_context_menu_tile.dart';
import 'package:workplace/presentation/widget/drive_attachment_picker_button.dart';

/// Per-composer: the files land in the account that composer writes in.
typedef UploadFromUrlSupportedGetter = bool Function(String? composerId);

typedef OnDrivePickStateChanged =
    Future<void> Function(String? composerId, DrivePickState state);

class WorkplaceComposerAttachmentExtension implements ComposerAttachmentPlugin {
  final ValueListenable<Uri?> workplaceUri;

  /// Read when the picker opens, so the JMAP capability is always current.
  final UploadFromUrlSupportedGetter uploadFromUrlSupported;
  final num? Function() maxAttachmentSizeBytesGetter;

  /// Per-composer: the remainder depends on what that composer already holds.
  final num? Function(String? composerId) remainingAttachmentCapacityBytesGetter;
  final OnDrivePickStateChanged? onPickState;

  final WorkplaceRepository repository;
  final WorkplaceAccessModeRunner accessModeRunner;

  late final _createIntentInteractor = CreateDriveIntentInteractor(repository);

  WorkplaceComposerAttachmentExtension({
    required this.workplaceUri,
    required this.uploadFromUrlSupported,
    required this.repository,
    required this.accessModeRunner,
    required this.maxAttachmentSizeBytesGetter,
    required this.remainingAttachmentCapacityBytesGetter,
    this.onPickState,
  });

  Future<WorkplaceIntent> _fetchIntent(
    Uri platformUrl, {
    required WorkplaceFilePickerConfigRequest filePickerConfig,
  }) => accessModeRunner.run(
        platformUrl,
        CreateDriveIntentCall(
          _createIntentInteractor,
          platformUrl,
          _toIntentConfig(filePickerConfig),
        ),
      );

  WorkplaceIntentConfig _toIntentConfig(WorkplaceFilePickerConfigRequest filePickerConfig) =>
      WorkplacePickIntentConfig(
        addAsLink: WorkplaceActionConfig(label: filePickerConfig.sharingLink.label),
        addAsAttachment: filePickerConfig.downloadLink == null
            ? null
            : WorkplaceActionConfig(
                label: filePickerConfig.downloadLink!.label,
                maxFileSize: filePickerConfig.downloadLink!.maxFileSize,
                availableSize: filePickerConfig.downloadLink!.availableSize,
              ),
        theme: switch (filePickerConfig.theme.type) {
          WorkplaceThemeType.light => WorkplaceTheme.light,
          WorkplaceThemeType.dark => WorkplaceTheme.dark,
        },
      );

  @override
  Listenable get availability => workplaceUri;

  @override
  bool get isAvailable => workplaceUri.value != null;

  @override
  Widget buildToolbarButton(
    BuildContext context, {
    required String composerId,
    required ImagePaths imagePaths,
    ComposerToolbarButtonStyle style = const ComposerToolbarButtonStyle(),
  }) {
    return ValueListenableBuilder<Uri?>(
      valueListenable: workplaceUri,
      builder: (_, uri, __) {
        if (uri == null) return const SizedBox.shrink();
        return DriveAttachmentPickerButton(
          composerId: composerId,
          imagePaths: imagePaths,
          style: style,
          session: _sessionFor(uri, composerId),
          onPickCallback: onPickState == null
              ? null
              : (state) => onPickState!(composerId, state),
        );
      },
    );
  }

  @override
  Widget buildContextMenuTile(
    BuildContext context, {
    required ImagePaths imagePaths,
    String? composerId,
    VoidCallback? onDismiss,
  }) {
    return ValueListenableBuilder<Uri?>(
      valueListenable: workplaceUri,
      builder: (_, uri, __) {
        if (uri == null) return const SizedBox.shrink();
        return DriveAttachmentContextMenuTile(
          imagePaths: imagePaths,
          session: _sessionFor(uri, composerId),
          onDismiss: onDismiss,
          onPickCallback: onPickState == null
              ? null
              : (state) => onPickState!(composerId, state),
        );
      },
    );
  }

  DrivePickerSession _sessionFor(Uri uri, String? composerId) => DrivePickerSession(
        uploadFromUrlSupported: () => uploadFromUrlSupported(composerId),
        maxAttachmentSizeBytesGetter: maxAttachmentSizeBytesGetter,
        remainingAttachmentCapacityBytesGetter: () =>
            remainingAttachmentCapacityBytesGetter(composerId),
        onFetchIntent: ({required filePickerConfig}) => _fetchIntent(
          uri,
          filePickerConfig: filePickerConfig,
        ),
      );
}
