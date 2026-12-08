import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/http/converter/capabilities_converter.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/core/session/session.dart';
import 'package:model/blob_access/unauthenticated_blob_access_capability.dart';
import 'package:tmail_ui_user/features/home/data/extensions/session_hive_obj_extension.dart';
import 'package:tmail_ui_user/features/home/domain/extensions/session_extensions.dart';

import '../../fixtures/session_fixtures.dart';

void main() {
  group('SessionHiveObj test', () {
    test('toSession() should return parsing correctly session', () {
      final sessionHiveObj = SessionFixtures.aliceSession.toHiveObj();
      final sessionParsed = sessionHiveObj.toSession();

      expect(sessionParsed.accounts.length, equals(SessionFixtures.aliceSession.accounts.length));
    });

    test('keeps the blob access capability on the session and on an account', () {
      final identifier = SessionExtensions.linagoraUnauthenticatedBlobAccessCapability;
      final session = Session.fromJson(
        {
          'capabilities': {
            identifier.value.toString(): {'endpoint': 'https://jmap.example.com/{blobId}', 'tokenTtlInSeconds': 300},
          },
          'accounts': {
            'delegated': {
              'name': 'Delegated',
              'isPersonal': false,
              'isReadOnly': false,
              'accountCapabilities': {identifier.value.toString(): <String, dynamic>{}},
            },
          },
          'primaryAccounts': <String, dynamic>{},
          'username': 'user@example.com',
          'apiUrl': 'https://jmap.example.com/jmap',
          'downloadUrl': 'https://jmap.example.com/download',
          'uploadUrl': 'https://jmap.example.com/upload',
          'eventSourceUrl': 'https://jmap.example.com/events',
          'state': 'state',
        },
        converter: CapabilitiesConverter()
          ..addConverters(SessionExtensions.customMapCapabilitiesConverter),
      );

      final restored = session.toHiveObj().toSession();

      final sessionCapability = restored.capabilities[identifier];
      expect(sessionCapability, isA<UnauthenticatedBlobAccessCapability>());
      expect((sessionCapability as UnauthenticatedBlobAccessCapability).endpoint,
          'https://jmap.example.com/{blobId}');
      final accountCapability =
          restored.accounts[AccountId(Id('delegated'))]!.accountCapabilities[identifier];
      expect(accountCapability, isA<UnauthenticatedBlobAccessCapability>());
    });
  });
}
