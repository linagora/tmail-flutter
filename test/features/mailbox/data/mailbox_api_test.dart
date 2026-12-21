import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/http/http_client.dart';
import 'package:jmap_dart_client/jmap/core/error/error_type.dart';
import 'package:jmap_dart_client/jmap/core/error/method/error_method_response.dart';
import 'package:jmap_dart_client/jmap/core/error/method/exception/error_method_response_exception.dart';
import 'package:jmap_dart_client/jmap/core/error/set_error.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/core/properties/properties.dart';
import 'package:jmap_dart_client/jmap/core/state.dart';
import 'package:jmap_dart_client/jmap/mail/mailbox/mailbox.dart';
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:model/extensions/account_id_extensions.dart';
import 'package:model/mailbox/presentation_mailbox.dart';
import 'package:tmail_ui_user/features/mailbox/data/network/mailbox_api.dart';
import 'package:tmail_ui_user/features/mailbox/domain/extensions/role_extension.dart';
import 'package:uuid/uuid.dart';

import '../../../fixtures/account_fixtures.dart';
import '../../../fixtures/session_fixtures.dart';

import 'mailbox_api_test.mocks.dart';

@GenerateNiceMocks([
  MockSpec<HttpClient>(),
  MockSpec<Uuid>()
])
void main() {
  group('MailboxAPI::', () {
    late HttpClient httpClient;
    late Uuid uuid;
    late MailboxAPI mailboxAPI;

    final accountId = AccountFixtures.aliceAccountId;
    final session = SessionFixtures.aliceSession;

    final mapRoles = <Id, Role>{
      Id('sent-create-id'): PresentationMailbox.roleSent,
      Id('outbox-create-id'): PresentationMailbox.roleOutbox,
    };

    setUp(() {
      httpClient = MockHttpClient();
      uuid = MockUuid();

      mailboxAPI = MailboxAPI(httpClient, uuid);
    });

    group('createDefaultMailbox::', () {
      test('Should return full mailbox with input is a list roles when create mailbox success', () async {
        final mapResponseData = {
          "methodResponses": [
            [
              "Mailbox/set",
              {
                "oldState": "105",
                "newState": "107",
                "created": {
                  "sent-create-id": {
                    "id": "sent-id",
                    "myRights": {
                      "mayReadItems": true,
                      "mayAddItems": true,
                      "mayRemoveItems": true,
                      "mayCreateChild": true,
                      "mayDelete": true,
                      "maySubmit": true,
                      "maySetSeen": true,
                      "maySetKeywords": true,
                      "mayAdmin": true,
                      "mayRename": true
                    },
                    "totalEmails": 0,
                    "unreadEmails": 0,
                    "totalThreads": 0,
                    "unreadThreads": 0,
                    "isSeenShared": false,
                    "sortOrder": 10,
                    "showAsLabel": true
                  },
                  "outbox-create-id": {
                    "id": "outbox-id",
                    "myRights": {
                      "mayReadItems": true,
                      "mayAddItems": true,
                      "mayRemoveItems": true,
                      "mayCreateChild": true,
                      "mayDelete": true,
                      "maySubmit": true,
                      "maySetSeen": true,
                      "maySetKeywords": true,
                      "mayAdmin": true,
                      "mayRename": true
                    },
                    "totalEmails": 0,
                    "unreadEmails": 0,
                    "totalThreads": 0,
                    "unreadThreads": 0,
                    "isSeenShared": false,
                    "sortOrder": 10,
                    "showAsLabel": true
                  }
                },
                "updated": null,
                "destroyed": null,
                "notCreated": null,
                "notUpdated": null,
                "notDestroyed": null,
                "accountId": accountId.asString,
              },
              "c0"
            ]
          ],
          "sessionState": "0"
        };

        when(httpClient.post(
          '',
          data: anyNamed('data'),
          cancelToken: anyNamed('cancelToken'),
        )).thenAnswer((_) async => mapResponseData);

        final mailboxRecords = await mailboxAPI.createDefaultMailbox(
          session,
          accountId,
          mapRoles,
        );

        final listMailbox = mailboxRecords.$1;
        final mapErrors = mailboxRecords.$2;

        verify(httpClient.post(
          '',
          data: anyNamed('data'),
          cancelToken: anyNamed('cancelToken'),
        ));
        expect(listMailbox.length, mapRoles.length);
        expect(mapErrors.isEmpty, isTrue);
        expect(
          listMailbox.any((mailbox) => mailbox.name!.name == PresentationMailbox.roleSent.mailboxName),
          isTrue,
        );
        expect(
          listMailbox.any((mailbox) => mailbox.name!.name == PresentationMailbox.roleOutbox.mailboxName),
          isTrue,
        );
      });

      test('Should return some mailbox list with input is a list roles when create mailbox fail', () async {
        final mapResponseData = {
          "methodResponses": [
            [
              "Mailbox/set",
              {
                "oldState": "105",
                "newState": "107",
                "created": {
                  "sent-create-id": {
                    "id": "sent-id",
                    "myRights": {
                      "mayReadItems": true,
                      "mayAddItems": true,
                      "mayRemoveItems": true,
                      "mayCreateChild": true,
                      "mayDelete": true,
                      "maySubmit": true,
                      "maySetSeen": true,
                      "maySetKeywords": true,
                      "mayAdmin": true,
                      "mayRename": true
                    },
                    "totalEmails": 0,
                    "unreadEmails": 0,
                    "totalThreads": 0,
                    "unreadThreads": 0,
                    "isSeenShared": false,
                    "sortOrder": 10,
                    "showAsLabel": true
                  }
                },
                "updated": null,
                "destroyed": null,
                "notCreated": {
                  "outbox-create-id": {
                    "type": "invalidProperties",
                    "properties": [
                      "role"
                    ]
                  }
                },
                "notUpdated": null,
                "notDestroyed": null,
                "accountId": accountId.asString,
              },
              "c0"
            ]
          ],
          "sessionState": "0"
        };

        when(httpClient.post(
          '',
          data: anyNamed('data'),
          cancelToken: anyNamed('cancelToken'),
        )).thenAnswer((_) async => mapResponseData);

        final mailboxRecords = await mailboxAPI.createDefaultMailbox(
          session,
          accountId,
          mapRoles,
        );

        final listMailbox = mailboxRecords.$1;
        final mapErrors = mailboxRecords.$2;

        verify(httpClient.post(
          '',
          data: anyNamed('data'),
          cancelToken: anyNamed('cancelToken'),
        ));

        expect(listMailbox.length, lessThan(mapRoles.length));
        expect(mapErrors.isNotEmpty, isTrue);
        expect(
          listMailbox.any((mailbox) => mailbox.name?.name == PresentationMailbox.roleSent.mailboxName),
          isTrue,
        );
        expect(
          listMailbox.every((mailbox) => mailbox.name?.name != PresentationMailbox.roleOutbox.mailboxName),
          isTrue,
        );
      });

      test('Should throw exception when http client throw exception', () async {
        when(httpClient.post(
          '',
          data: anyNamed('data'),
          cancelToken: anyNamed('cancelToken'),
        )).thenThrow(Exception());

        expect(
          () => mailboxAPI.createDefaultMailbox(session, accountId, mapRoles),
          throwsA(isA<Exception>()),
        );
      });
    });

    group('setRoleDefaultMailbox::', () {
      final listMailbox = <Mailbox>[
        Mailbox(
          id: MailboxId(Id('sent-id')),
          name: MailboxName(PresentationMailbox.roleSent.mailboxName),
          role: PresentationMailbox.roleSent,
          isSubscribed: IsSubscribed(true),
        ) ,
        Mailbox(
          id: MailboxId(Id('outbox-id')),
          name: MailboxName(PresentationMailbox.roleOutbox.mailboxName),
          role: PresentationMailbox.roleOutbox,
          isSubscribed: IsSubscribed(true),
        )
      ];

      test('Should return full mailbox with role when update role mailbox success', () async {
        final mapResponseData = {
          "methodResponses": [
            [
              "Mailbox/set",
              {
                "oldState": "105",
                "newState": "107",
                "created": null,
                "updated": {
                  'sent-id': null,
                  'outbox-id': null
                },
                "destroyed": null,
                "notCreated": null,
                "notUpdated": null,
                "notDestroyed": null,
                "accountId": accountId.asString,
              },
              "c0"
            ]
          ],
          "sessionState": "0"
        };

        when(httpClient.post(
          '',
          data: anyNamed('data'),
          cancelToken: anyNamed('cancelToken'),
        )).thenAnswer((_) async => mapResponseData);

        final mailboxRecords = await mailboxAPI.setRoleDefaultMailbox(
          session,
          accountId,
          listMailbox,
        );

        final newListMailbox = mailboxRecords.$1;
        final mapErrors = mailboxRecords.$2;

        verify(httpClient.post(
          '',
          data: anyNamed('data'),
          cancelToken: anyNamed('cancelToken'),
        ));
        expect(newListMailbox.length, listMailbox.length);
        expect(mapErrors.isEmpty, isTrue);
        expect(
          newListMailbox.any((mailbox) => mailbox.role == PresentationMailbox.roleSent),
          isTrue,
        );
        expect(
          newListMailbox.any((mailbox) => mailbox.role == PresentationMailbox.roleOutbox),
          isTrue,
        );
      });

      test('Should return some mailbox with role when update role mailbox fail', () async {
        final mapResponseData = {
          "methodResponses": [
            [
              "Mailbox/set",
              {
                "oldState": "105",
                "newState": "107",
                "created": null,
                "updated": {
                  'sent-id': null
                },
                "destroyed": null,
                "notCreated": null,
                "notUpdated": {
                  "outbox-id": {
                    "type": "invalidProperties",
                    "properties": [
                      "role"
                    ]
                  }
                },
                "notDestroyed": null,
                "accountId": accountId.asString,
              },
              "c0"
            ]
          ],
          "sessionState": "0"
        };

        when(httpClient.post(
          '',
          data: anyNamed('data'),
          cancelToken: anyNamed('cancelToken'),
        )).thenAnswer((_) async => mapResponseData);

        final mailboxRecords = await mailboxAPI.setRoleDefaultMailbox(
          session,
          accountId,
          listMailbox,
        );

        final newListMailbox = mailboxRecords.$1;
        final mapErrors = mailboxRecords.$2;

        verify(httpClient.post(
          '',
          data: anyNamed('data'),
          cancelToken: anyNamed('cancelToken'),
        ));

        expect(newListMailbox.length,listMailbox.length);
        expect(mapErrors.isNotEmpty, isTrue);
        expect(
          newListMailbox.any((mailbox) => mailbox.role == PresentationMailbox.roleSent),
          isTrue,
        );
        expect(
          newListMailbox.every((mailbox) => mailbox.role != PresentationMailbox.roleOutbox),
          isTrue,
        );
      });

      test('Should throw exception when http client throw exception', () async {
        when(httpClient.post(
          '',
          data: anyNamed('data'),
          cancelToken: anyNamed('cancelToken'),
        )).thenThrow(Exception());

        expect(
          () => mailboxAPI.setRoleDefaultMailbox(session, accountId, listMailbox),
          throwsA(isA<Exception>()),
        );
      });
    });

    group('getMailboxByRole::', () {
      List<Object> errorInvocation(ErrorType type, String methodCallId) =>
          ["error", {"type": type.value}, methodCallId];

      void serverAnswers(List<Object> query, List<Object> get) {
        when(httpClient.post(
          '',
          data: anyNamed('data'),
          cancelToken: anyNamed('cancelToken'),
        )).thenAnswer((_) async => {
          "methodResponses": [query, get],
          "sessionState": "0",
        });
      }

      test('Should return the mailbox Mailbox/get finds for the role', () async {
        serverAnswers(
          ["Mailbox/query", {
            "accountId": accountId.asString,
            "queryState": "1",
            "canCalculateChanges": false,
            "position": 0,
            "ids": ["sent-id"],
          }, "c0"],
          ["Mailbox/get", {
            "accountId": accountId.asString,
            "state": "1",
            "list": [{"id": "sent-id", "role": "sent"}],
            "notFound": [],
          }, "c1"],
        );

        final result = await mailboxAPI.getMailboxByRole(session, accountId, PresentationMailbox.roleSent);

        expect(result.mailbox?.id, MailboxId(Id('sent-id')));
      });

      test('Should return the mailbox Mailbox/get finds '
          'when the Mailbox/query answer misses fields the role lookup does not read', () async {
        serverAnswers(
          ["Mailbox/query", {"accountId": accountId.asString, "ids": ["sent-id"]}, "c0"],
          ["Mailbox/get", {
            "accountId": accountId.asString,
            "state": "1",
            "list": [{"id": "sent-id", "role": "sent"}],
            "notFound": [],
          }, "c1"],
        );

        final result = await mailboxAPI.getMailboxByRole(session, accountId, PresentationMailbox.roleSent);

        expect(result.mailbox?.id, MailboxId(Id('sent-id')));
      });

      test('Should throw the Mailbox/query error '
          'when Mailbox/get fails only because it references the failed Mailbox/query', () async {
        serverAnswers(
          errorInvocation(ErrorMethodResponse.accountNotFound, "c0"),
          errorInvocation(ErrorMethodResponse.invalidResultReference, "c1"),
        );

        await expectLater(
          mailboxAPI.getMailboxByRole(session, accountId, PresentationMailbox.roleSent),
          throwsA(isA<ErrorMethodResponseException>().having(
            (exception) => exception.errorResponse,
            'errorResponse',
            isA<AccountNotFoundMethodResponse>(),
          )),
        );
      });
    });

    group('getChanges::', () {
      test('Should send maxChanges capped by the session maxObjectsInGet', () async {
        when(httpClient.post(
          '',
          data: anyNamed('data'),
          cancelToken: anyNamed('cancelToken'),
        )).thenAnswer((_) async => {
          "methodResponses": [
            [
              "Mailbox/changes",
              {
                "accountId": accountId.asString,
                "oldState": "old",
                "newState": "new",
                "hasMoreChanges": false,
                "created": [],
                "updated": [],
                "destroyed": [],
              },
              "c0"
            ],
            for (final callId in ['c1', 'c2'])
              [
                "Mailbox/get",
                {
                  "accountId": accountId.asString,
                  "state": "new",
                  "list": [],
                  "notFound": [],
                },
                callId
              ],
          ],
          "sessionState": "0"
        });

        await mailboxAPI.getChanges(
          SessionFixtures.getAliceSessionWithMaxObjectsInGet(30),
          accountId,
          State('old'),
        );

        final sent = verify(httpClient.post(
          '',
          data: captureAnyNamed('data'),
          cancelToken: anyNamed('cancelToken'),
        )).captured.single as Map<String, dynamic>;
        final changesArgs = (sent['methodCalls'] as List).first[1] as Map<String, dynamic>;
        expect(changesArgs['maxChanges'], 30);
      });

      test('Should ask again without maxChanges when the server cannot split a single change', () async {
        var calls = 0;
        when(httpClient.post(
          '',
          data: anyNamed('data'),
          cancelToken: anyNamed('cancelToken'),
        )).thenAnswer((_) async {
          calls++;
          if (calls == 1) {
            return {
              "methodResponses": [
                ["error", {"type": "cannotCalculateChanges"}, "c0"],
                ["error", {"type": "invalidResultReference"}, "c1"],
                ["error", {"type": "invalidResultReference"}, "c2"],
              ],
              "sessionState": "0"
            };
          }
          return {
            "methodResponses": [
              [
                "Mailbox/changes",
                {
                  "accountId": accountId.asString,
                  "oldState": "old",
                  "newState": "new",
                  "hasMoreChanges": false,
                  "created": [],
                  "updated": [],
                  "destroyed": [],
                },
                "c0"
              ],
              for (final callId in ['c1', 'c2'])
                [
                  "Mailbox/get",
                  {
                    "accountId": accountId.asString,
                    "state": "new",
                    "list": [],
                    "notFound": [],
                  },
                  callId
                ],
            ],
            "sessionState": "0"
          };
        });

        final result = await mailboxAPI.getChanges(
          SessionFixtures.getAliceSessionWithMaxObjectsInGet(30),
          accountId,
          State('old'),
        );

        final sent = verify(httpClient.post(
          '',
          data: captureAnyNamed('data'),
          cancelToken: anyNamed('cancelToken'),
        )).captured.cast<Map<String, dynamic>>();
        final sentMaxChanges = sent
            .map((request) => (request['methodCalls'] as List).first[1]['maxChanges'])
            .toList();
        expect(sentMaxChanges, [30, null]);
        expect(result.newStateChanges, State('new'));
      });

      test('Should rethrow a method error other than cannotCalculateChanges without asking again', () async {
        when(httpClient.post(
          '',
          data: anyNamed('data'),
          cancelToken: anyNamed('cancelToken'),
        )).thenAnswer((_) async => {
          "methodResponses": [
            ["error", {"type": "serverFail"}, "c0"],
            ["error", {"type": "invalidResultReference"}, "c1"],
            ["error", {"type": "invalidResultReference"}, "c2"],
          ],
          "sessionState": "0"
        });

        await expectLater(
          mailboxAPI.getChanges(
            SessionFixtures.getAliceSessionWithMaxObjectsInGet(30),
            accountId,
            State('old'),
          ),
          throwsA(isA<ErrorMethodResponseException>().having(
            (e) => e.errorResponse,
            'errorResponse',
            isA<ServerFailMethodResponse>(),
          )),
        );
        verify(httpClient.post(
          '',
          data: anyNamed('data'),
          cancelToken: anyNamed('cancelToken'),
        )).called(1);
      });

      group('updated mailbox properties::', () {
        Map<String, dynamic> countsOnlyAnswer() => {
          "methodResponses": [
            [
              "Mailbox/changes",
              {
                "accountId": accountId.asString,
                "oldState": "old",
                "newState": "new",
                "hasMoreChanges": false,
                "updatedProperties": ["totalEmails", "unreadEmails", "totalThreads", "unreadThreads"],
                "created": [],
                "updated": ["inbox-id"],
                "destroyed": [],
              },
              "c0"
            ],
            [
              "Mailbox/get",
              {
                "accountId": accountId.asString,
                "state": "new",
                "list": [
                  {
                    "id": "inbox-id",
                    "totalEmails": 4,
                    "unreadEmails": 2,
                    "totalThreads": 4,
                    "unreadThreads": 2,
                  },
                ],
                "notFound": [],
              },
              "c1"
            ],
            [
              "Mailbox/get",
              {"accountId": accountId.asString, "state": "new", "list": [], "notFound": []},
              "c2"
            ],
          ],
          "sessionState": "0"
        };

        Map<String, dynamic> sentUpdatedMailboxGet() {
          final sent = verify(httpClient.post(
            '',
            data: captureAnyNamed('data'),
            cancelToken: anyNamed('cancelToken'),
          )).captured.single as Map<String, dynamic>;
          final getUpdated = (sent['methodCalls'] as List)[1] as List;
          expect(getUpdated[0], 'Mailbox/get');
          return getUpdated[1] as Map<String, dynamic>;
        }

        setUp(() {
          when(httpClient.post(
            '',
            data: anyNamed('data'),
            cancelToken: anyNamed('cancelToken'),
          )).thenAnswer((_) async => countsOnlyAnswer());
        });

        test('Should refer to the updatedProperties of Mailbox/changes when no properties are given', () async {
          final result = await mailboxAPI.getChanges(session, accountId, State('old'));

          final args = sentUpdatedMailboxGet();
          expect(args['#properties'], {
            'resultOf': 'c0',
            'name': 'Mailbox/changes',
            'path': '/updatedProperties',
          });
          expect(args.containsKey('properties'), isFalse);
          expect(result.updatedProperties?.value, {'totalEmails', 'unreadEmails', 'totalThreads', 'unreadThreads'});
        });

        test('Should list the given properties instead of referring to updatedProperties', () async {
          await mailboxAPI.getChanges(
            session,
            accountId,
            State('old'),
            properties: Properties({'id', 'name', 'unreadEmails'}),
          );

          final args = sentUpdatedMailboxGet();
          expect(args['properties'], ['id', 'name', 'unreadEmails']);
          expect(args.containsKey('#properties'), isFalse);
        });
      });
    });

    group('clearMailbox method test', () {
      final trashMailboxId = MailboxId(Id('trash-id'));
      final notFoundMailboxId = MailboxId(Id('notFoundMailboxId'));

      test('Should return totalDeletedMessagesCount when clear mailbox success', () async {
        final mapResponseData = {
          "methodResponses": [
            [
              "Mailbox/clear",
              {
                "accountId": accountId.asString,
                "totalDeletedMessagesCount": 10,
              },
              "c0"
            ]
          ],
          "sessionState": "0"
        };

        when(httpClient.post(
          '',
          data: anyNamed('data'),
          cancelToken: anyNamed('cancelToken'),
        )).thenAnswer((_) async => mapResponseData);

        final result = await mailboxAPI.clearMailbox(
          session,
          accountId,
          trashMailboxId,
        );

        verify(httpClient.post(
          '',
          data: anyNamed('data'),
          cancelToken: anyNamed('cancelToken'),
        ));

        expect(result.value, 10);
      });

      test('Should return notCleared when clear mailbox fail with mailbox id not found', () async {
        final mapResponseData = {
          "methodResponses": [
            [
              "Mailbox/clear",
              {
                "accountId": accountId.asString,
                "notCleared": {
                 "type": "notFound",
                 "description": "${notFoundMailboxId.id.value} can not be found"
                }
              },
              "c0"
            ]
          ],
          "sessionState": "0"
        };

        when(httpClient.post(
          '',
          data: anyNamed('data'),
          cancelToken: anyNamed('cancelToken'),
        )).thenAnswer((_) async => mapResponseData);

        expect(
          () => mailboxAPI.clearMailbox(session, accountId, notFoundMailboxId),
          throwsA(isA<SetError>()),
        );
      });

      test('Should throw exception when http client throw exception', () async {
        when(httpClient.post(
          '',
          data: anyNamed('data'),
          cancelToken: anyNamed('cancelToken'),
        )).thenThrow(Exception());

        expect(
          () => mailboxAPI.clearMailbox(session, accountId, trashMailboxId),
          throwsA(isA<Exception>()),
        );
      });
    });
  });
}
