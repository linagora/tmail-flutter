import '../../domain/entity/workplace_intent_config.dart';
import 'workplace_enums.dart';
import 'workplace_intent_request.dart';

/// Turns an intent config into the `action` and `data` of `POST /intents`.
abstract final class WorkplaceIntentDataBuilder {
  static WorkplaceAction actionOf(WorkplaceIntentConfig config) =>
      switch (config) {
        WorkplacePickIntentConfig() => WorkplaceAction.pick,
        WorkplaceUploadIntentConfig() => WorkplaceAction.upload,
        WorkplaceLookupIntentConfig() => WorkplaceAction.lookup,
        WorkplaceMoveIntentConfig() => WorkplaceAction.move,
      };

  static Map<String, dynamic> dataOf(WorkplaceIntentConfig config) =>
      switch (config) {
        WorkplacePickIntentConfig() => _pickData(config),
        WorkplaceUploadIntentConfig() => _uploadData(config),
        WorkplaceLookupIntentConfig() => _lookupData(config),
        WorkplaceMoveIntentConfig() => _moveData(config),
      };

  static Map<String, dynamic> _uploadData(WorkplaceUploadIntentConfig config) => {
        'url': config.request.url.toString(),
        'folderId': WorkplaceMagicFolder.mail.value,
        'name': config.request.name,
        'reference': config.request.reference.toJson(),
      };

  static Map<String, dynamic> _lookupData(WorkplaceLookupIntentConfig config) => {
        'references': [for (final ref in config.references) ref.toJson()],
      };

  static Map<String, dynamic> _moveData(WorkplaceMoveIntentConfig config) => {
        'fileIds': config.fileIds,
        'tabs': const ['drive'],
        if (config.defaultDirId != null) 'defaultDirId': config.defaultDirId,
        if (config.confirmLabel != null) 'confirmLabel': config.confirmLabel,
        if (config.theme != null)
          'theme': WorkplaceThemeConfigRequest.fromEntity(config.theme!).toJson(),
      };

  static Map<String, dynamic> _pickData(WorkplacePickIntentConfig config) =>
      WorkplaceFilePickerConfigRequest(
        sharingLink: WorkplaceActionConfigRequest.fromEntity(config.addAsLink),
        downloadLink: config.addAsAttachment == null
            ? null
            : WorkplaceActionConfigRequest.fromEntity(config.addAsAttachment!),
        theme: WorkplaceThemeConfigRequest.fromEntity(config.theme),
      ).toJson();
}
