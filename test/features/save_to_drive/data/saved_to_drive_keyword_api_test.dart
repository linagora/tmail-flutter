import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/http/http_client.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:jmap_dart_client/jmap/core/error/method/error_method_response.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/core/session/session.dart';
import 'package:jmap_dart_client/jmap/mail/email/email.dart';
import 'package:tmail_ui_user/features/save_to_drive/data/network/saved_to_drive_keyword_api.dart';

const _endpoint = 'https://jmap.example.com/jmap';
final _accountId = AccountId(Id('account'));
final _emailId = EmailId(Id('email'));

void main() {
  late _FakeHttpClient client;
  late SavedToDriveKeywordApi api;
  late Session session;

  setUp(() {
    client = _FakeHttpClient();
    api = SavedToDriveKeywordApi(client);
    session = Session.fromJson({
      'capabilities': <String, dynamic>{},
      'accounts': <String, dynamic>{},
      'primaryAccounts': <String, dynamic>{},
      'username': 'user@example.com',
      'apiUrl': _endpoint,
      'downloadUrl': _endpoint,
      'uploadUrl': _endpoint,
      'eventSourceUrl': _endpoint,
      'state': 'session-state',
    });
  });

  test('sends an Email/set update with only the savedtodrive keyword patch', () async {
    client.response = {
      'updated': {'email': null},
    };

    await api.markSavedToDrive(session, _accountId, _emailId);

    final request = client.requests.single;
    expect(request['using'], unorderedEquals([
      'urn:ietf:params:jmap:core',
      'urn:ietf:params:jmap:mail',
    ]));
    final call = (request['methodCalls'] as List).single as List<dynamic>;
    expect(call.take(2), [
      'Email/set',
      {
        'accountId': 'account',
        'update': {
          'email': {'keywords/savedtodrive': true},
        },
      },
    ]);
  });

  test('throws the set error when updated omits the requested email', () async {
    client.response = {
      'updated': {'other-email': null},
      'notUpdated': {
        'email': {'type': 'invalidArguments'},
      },
    };

    await expectLater(
      api.markSavedToDrive(session, _accountId, _emailId),
      throwsA(isA<InvalidArgumentsMethodResponse>()),
    );
  });
}

class _FakeHttpClient implements HttpClient {
  final requests = <Map<String, dynamic>>[];
  late Map<String, dynamic> response;

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName != #post) return super.noSuchMethod(invocation);
    final request = invocation.namedArguments[#data] as Map<String, dynamic>;
    requests.add(request);
    final call = (request['methodCalls'] as List).single as List<dynamic>;
    return Future.value(<String, dynamic>{
      'methodResponses': [
        ['Email/set', {'accountId': 'account', ...response}, call[2]],
      ],
      'sessionState': 'session-state',
    });
  }
}
