import 'package:delegation/delegation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:jmap_dart_client/jmap/core/error/set_error.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/core/patch_object.dart';
import 'package:jmap_dart_client/jmap/core/request/reference_path.dart';
import 'package:jmap_dart_client/jmap/core/request/request_invocation.dart';
import 'package:jmap_dart_client/jmap/core/request/result_reference.dart';
import 'package:jmap_dart_client/jmap/core/state.dart';

import '../method_fixtures.dart';

void main() {
  group('SetDelegateMethod', () {
    final accountId = AccountId(Id('account-a'));
    final creationId = Id('c0');
    final delegateId = Id('delegate-1');

    // The request body is the method's own JSON, checked by the toJson tests.
    Future<SetDelegateResponse?> execute(SetDelegateMethod method, Map<String, dynamic> methodResult) async {
      final dio = createDio();
      DioAdapter(dio: dio).onPost(
        '',
        (server) => server.reply(200, {
          'sessionState': 'state',
          'methodResponses': [
            ['Delegate/set', {'accountId': 'account-a', 'newState': 's2', ...methodResult}, 'c0'],
          ],
        }),
        data: {
          'using': [
            'urn:ietf:params:jmap:core',
            'urn:apache:james:params:jmap:delegation',
          ],
          'methodCalls': [
            ['Delegate/set', method.toJson(), 'c0'],
          ],
        },
        headers: createJMAPHeader(),
      );

      final builder = createBuilder(dio);
      final invocation = builder.invocation(method);
      final result = await (builder..usings(method.requiredCapabilities)).build().execute();
      return result.parse<SetDelegateResponse>(
        invocation.methodCallId,
        SetDelegateResponse.deserialize,
      );
    }

    final missingDelegateId = Id('delegate-2');
    final missingDelegate = {
      'delegate-2': {'type': 'notFound'},
    };

    void expectOnlyMissingDelegate(Map<Id, SetError>? refused) {
      expect(refused!.keys, [missingDelegateId]);
      expect(refused[missingDelegateId]!.type.value, 'notFound');
    }

    test('should send only accountId when nothing is set', () {
      expect(SetDelegateMethod(accountId).toJson(), {'accountId': 'account-a'});
    });

    Map<String, dynamic> createJson(DelegateCreation creation) =>
        (SetDelegateMethod(accountId)..addCreate(creationId, creation)).toJson();

    test('should send create as username objects keyed by creation id', () {
      expect(createJson(DelegateCreation(username: 'bob@example.com'))['create'], {
        'c0': {'username': 'bob@example.com'},
      });
    });

    test('should send sendAs false on create when the delegate may only send on my behalf', () {
      expect(createJson(DelegateCreation(username: 'bob@example.com', sendAs: false))['create'], {
        'c0': {'username': 'bob@example.com', 'sendAs': false},
      });
    });

    test('should send the sendAs patch keyed by delegate id on update', () {
      final method = SetDelegateMethod(accountId)
        ..addUpdates({delegateId: PatchObject({'sendAs': false})});

      expect(method.toJson(), {
        'accountId': 'account-a',
        'update': {
          'delegate-1': {'sendAs': false},
        },
      });
    });

    test('should tell apart methods that differ only by their update', () {
      final enable = SetDelegateMethod(accountId)..addUpdates({delegateId: PatchObject({'sendAs': true})});
      final disable = SetDelegateMethod(accountId)..addUpdates({delegateId: PatchObject({'sendAs': false})});

      expect(enable, isNot(disable));
    });

    test('should tell apart creations that differ only by sendAs', () {
      expect(DelegateCreation(username: 'bob@example.com'), DelegateCreation(username: 'bob@example.com', sendAs: true));
      expect(DelegateCreation(username: 'bob@example.com'), isNot(DelegateCreation(username: 'bob@example.com', sendAs: false)));
    });

    test('should tell apart responses that differ only by notUpdated', () {
      SetDelegateResponse response(Map<Id, SetError>? notUpdated) =>
          SetDelegateResponse(accountId, newState: State('s2'), updated: {delegateId: null}, notUpdated: notUpdated);

      expect(response(null), response(null));
      expect(response(null), isNot(response({delegateId: SetError(SetError.notFound)})));
    });

    test('should parse updated and notUpdated', () async {
      final response = await execute(
        SetDelegateMethod(accountId)..addUpdates({delegateId: PatchObject({'sendAs': false})}),
        {
          'updated': {'delegate-1': null},
          'notUpdated': missingDelegate,
        },
      );

      expect(response!.updated!.keys, [delegateId]);
      expectOnlyMissingDelegate(response.notUpdated);
      expect(response.created, isNull);
    });

    test('should send destroy ids and keep ifInState and #destroy', () {
      final method = SetDelegateMethod(accountId)
        ..addIfInState(State('s1'))
        ..addDestroy({delegateId})
        ..addReferenceDestroy(
          ResultReference(MethodCallId('c0'), MethodName('Delegate/get'), ReferencePath.idsPath),
        );

      expect(method.toJson(), {
        'accountId': 'account-a',
        'ifInState': 's1',
        'destroy': ['delegate-1'],
        '#destroy': {'resultOf': 'c0', 'name': 'Delegate/get', 'path': '/ids/*'},
      });
    });

    test('should parse created as creation id to server id', () async {
      final response = await execute(
        SetDelegateMethod(accountId)
          ..addCreate(creationId, DelegateCreation(username: 'bob@example.com')),
        {
          'created': {
            'c0': {'id': 'delegate-1'},
          },
        },
      );

      expect(response!.created, {creationId: delegateId});
      expect(response.notCreated, isNull);
    });

    test('should parse notCreated when the server refuses a create', () async {
      final response = await execute(
        SetDelegateMethod(accountId)
          ..addCreate(creationId, DelegateCreation(username: 'unknown@example.com')),
        {
          'notCreated': {
            'c0': {'type': 'invalidArguments', 'description': 'unknown user'},
          },
        },
      );

      expect(response!.created, isNull);
      expect(response.notCreated!.keys, [creationId]);
      expect(response.notCreated![creationId]!.type.value, 'invalidArguments');
    });

    test('should parse destroyed and notDestroyed', () async {
      final response = await execute(
        SetDelegateMethod(accountId)..addDestroy({delegateId}),
        {
          'destroyed': ['delegate-1'],
          'notDestroyed': missingDelegate,
        },
      );

      expect(response!.destroyed, {delegateId});
      expectOnlyMissingDelegate(response.notDestroyed);
    });
  });
}
