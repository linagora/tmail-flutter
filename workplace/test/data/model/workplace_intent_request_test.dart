import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:workplace/data/model/workplace_enums.dart';
import 'package:workplace/data/model/workplace_intent_data_builder.dart';
import 'package:workplace/data/model/workplace_intent_request.dart';
import 'package:workplace/domain/entity/drive_attachment_reference.dart';
import 'package:workplace/domain/entity/workplace_action_config.dart';
import 'package:workplace/domain/entity/workplace_intent_config.dart';

void main() {
  test('builds the LOOKUP action and serializes references', () {
    const config = WorkplaceLookupIntentConfig([
      DriveAttachmentReference(accountId: 'account', emailId: 'email', blobId: 'first'),
      DriveAttachmentReference(accountId: 'account', emailId: 'email', blobId: 'second'),
    ]);

    expect(WorkplaceIntentDataBuilder.actionOf(config), WorkplaceAction.lookup);
    expect(WorkplaceIntentDataBuilder.dataOf(config), {
      'references': [
        {'type': 'io.cozy.mails.attachments', 'id': 'account:email:first'},
        {'type': 'io.cozy.mails.attachments', 'id': 'account:email:second'},
      ],
    });
  });

  test('preserves the PICK request JSON bytes', () {
    const picker = WorkplaceFilePickerConfigRequest(
      sharingLink: WorkplaceActionConfigRequest(label: 'Link'),
      downloadLink: null,
      theme: WorkplaceThemeConfigRequest(type: WorkplaceThemeType.light),
    );
    final request = WorkplaceIntentRequest(
      data: WorkplaceIntentDataRequest(
        type: WorkplaceDataRequestType.intents,
        attributes: WorkplaceIntentAttributesRequest(
          action: WorkplaceAction.pick,
          type: WorkplaceDocType.files,
          permissions: const [WorkplacePermission.get],
          data: picker.toJson(),
        ),
      ),
    );

    expect(
      jsonEncode(request.toJson()),
      '{"data":{"type":"io.cozy.intents","attributes":{"action":"PICK",'
      '"type":"io.cozy.files","permissions":["GET"],"data":'
      '{"sharingLink":{"label":"Link"},"downloadLink":null,"theme":{"type":"light"}}}}}',
    );
  });

  group('WorkplaceActionConfigRequest::toJson::', () {
    test('includes maxFileSize and availableSize when both are set', () {
      const request = WorkplaceActionConfigRequest(
        label: 'Attachment',
        maxFileSize: 100,
        availableSize: 100,
      );

      final json = request.toJson();

      expect(json['maxFileSize'], equals(100));
      expect(json['availableSize'], equals(100));
    });

    test('omits maxFileSize and availableSize when both are null', () {
      const request = WorkplaceActionConfigRequest(label: 'Attachment');

      final json = request.toJson();

      expect(json.containsKey('maxFileSize'), isFalse);
      expect(json.containsKey('availableSize'), isFalse);
    });
  });

  group('WorkplaceActionConfigRequest::fromEntity::', () {
    test('copies maxFileSize and availableSize from the domain entity', () {
      const entity = WorkplaceActionConfig(
        label: 'Attachment',
        maxFileSize: 5000,
        availableSize: 5000,
      );

      final request = WorkplaceActionConfigRequest.fromEntity(entity);

      expect(request.label, equals('Attachment'));
      expect(request.maxFileSize, equals(5000));
      expect(request.availableSize, equals(5000));
    });

    test('copies null maxFileSize and availableSize when entity has none', () {
      const entity = WorkplaceActionConfig(label: 'Attachment');

      final request = WorkplaceActionConfigRequest.fromEntity(entity);

      expect(request.maxFileSize, isNull);
      expect(request.availableSize, isNull);
    });
  });
}
