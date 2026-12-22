import 'package:core/data/model/source_type/data_source_type.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/jmap/core/error/error_type.dart';
import 'package:jmap_dart_client/jmap/core/error/method/error_method_response.dart';
import 'package:jmap_dart_client/jmap/core/error/set_error.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/core/properties/properties.dart';
import 'package:jmap_dart_client/jmap/core/state.dart';
import 'package:jmap_dart_client/jmap/core/unsigned_int.dart';
import 'package:jmap_dart_client/jmap/mail/mailbox/mailbox.dart';
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:model/extensions/session_extension.dart';
import 'package:model/mailbox/mailbox_property.dart';
import 'package:tmail_ui_user/features/mailbox/data/datasource/mailbox_datasource.dart';
import 'package:tmail_ui_user/features/mailbox/data/datasource/state_datasource.dart';
import 'package:tmail_ui_user/features/mailbox/data/datasource_impl/mailbox_cache_datasource_impl.dart';
import 'package:tmail_ui_user/features/mailbox/data/model/mailbox_change_response.dart';
import 'package:tmail_ui_user/features/mailbox/data/model/state_cache.dart';
import 'package:tmail_ui_user/features/mailbox/data/model/state_type.dart';
import 'package:tmail_ui_user/features/mailbox/data/repository/mailbox_repository_impl.dart';
import 'package:tmail_ui_user/features/mailbox/domain/constants/mailbox_constants.dart';
import 'package:tmail_ui_user/features/mailbox/domain/exceptions/mailbox_exception.dart';
import 'package:tmail_ui_user/features/mailbox/domain/model/cache_mailbox_response.dart';
import 'package:tmail_ui_user/features/mailbox/domain/model/jmap_mailbox_response.dart';
import 'package:tmail_ui_user/features/mailbox/domain/repository/mailbox_repository.dart';
import 'package:tmail_ui_user/main/exceptions/remote/method_level_exception.dart';

import '../../../fixtures/mailbox_fixtures.dart';
import '../../../fixtures/session_fixtures.dart';
import '../../../fixtures/state_fixtures.dart';
import 'mailbox_respository_test.mocks.dart';

@GenerateMocks([
  MailboxDataSource,
  MailboxCacheDataSourceImpl,
  StateDataSource
])
void main() {
  late MailboxDataSource mailboxDataSource;
  late MailboxCacheDataSourceImpl mailboxCacheDataSourceImpl;
  late StateDataSource stateDataSource;
  late MailboxRepository mailboxRepository;

  final sessionFixture = SessionFixtures.aliceSession;
  final accountIdFixture = SessionFixtures.aliceSession.personalAccount.accountId;
  final userNameFixture = SessionFixtures.aliceSession.username;

  group('[getAllMailbox] method test', () {
    setUp(() {
      mailboxDataSource = MockMailboxDataSource();
      mailboxCacheDataSourceImpl = MockMailboxCacheDataSourceImpl();
      stateDataSource = MockStateDataSource();
      mailboxRepository = MailboxRepositoryImpl(
        {
          DataSourceType.network: mailboxDataSource,
          DataSourceType.local: mailboxCacheDataSourceImpl
        },
        stateDataSource);
    });

    test(
        'getAllMailbox SHOULD only return CacheMailboxResponse \n'
        'WHEN `getAllMailboxCache` has data \n'
        'AND getAllMailbox from JMAP throws NotFoundMailboxException',
    () async {
      when(mailboxCacheDataSourceImpl.getAllMailboxCache(accountIdFixture, userNameFixture))
        .thenAnswer((_) async => [
          MailboxFixtures.mailboxA,
          MailboxFixtures.mailboxB,
          MailboxFixtures.mailboxC,
          MailboxFixtures.mailboxD,
        ]);

      when(stateDataSource.getState(accountIdFixture, userNameFixture, StateType.mailbox))
        .thenAnswer((_) async => StateFixtures.currentMailboxState);

      when(mailboxDataSource.getAllMailbox(sessionFixture, accountIdFixture))
        .thenThrow(NotFoundMailboxException());

      final streamMailboxResponses = mailboxRepository.getAllMailbox(sessionFixture, accountIdFixture);

      await expectLater(
        streamMailboxResponses,
        emitsInOrder([
          CacheMailboxResponse(
            mailboxes: [
              MailboxFixtures.mailboxA,
              MailboxFixtures.mailboxB,
              MailboxFixtures.mailboxC,
              MailboxFixtures.mailboxD,
            ],
            state: StateFixtures.currentMailboxState
          ),
          emitsError(isA<NotFoundMailboxException>())
        ])
      );
    });

    test(
        'getAllMailbox SHOULD return [CacheMailboxResponse, JmapMailboxResponse] \n'
        'WHEN getAllMailbox from JMAP has JmapMailboxResponse with `list` property is not empty',
    () async {
      when(mailboxCacheDataSourceImpl.getAllMailboxCache(accountIdFixture, userNameFixture))
        .thenAnswer((_) async => [
          MailboxFixtures.mailboxA,
          MailboxFixtures.mailboxB,
          MailboxFixtures.mailboxC,
          MailboxFixtures.mailboxD,
        ]);

      when(stateDataSource.getState(accountIdFixture, userNameFixture, StateType.mailbox))
        .thenAnswer((_) async => StateFixtures.currentMailboxState);

      when(mailboxDataSource.getAllMailbox(sessionFixture, accountIdFixture))
        .thenAnswer((_) async => JmapMailboxResponse(
          mailboxes: [
            MailboxFixtures.mailboxA,
            MailboxFixtures.mailboxB,
            MailboxFixtures.mailboxC,
            MailboxFixtures.mailboxD,
          ],
          state: StateFixtures.currentMailboxState
        ));

      final streamMailboxResponses = mailboxRepository.getAllMailbox(sessionFixture, accountIdFixture);

      final listMailboxResponse = await streamMailboxResponses.toList();

      expect(listMailboxResponse.length, 2);
      expect(
        listMailboxResponse,
        containsAllInOrder([
          CacheMailboxResponse(
            mailboxes: [
              MailboxFixtures.mailboxA,
              MailboxFixtures.mailboxB,
              MailboxFixtures.mailboxC,
              MailboxFixtures.mailboxD,
            ],
            state: StateFixtures.currentMailboxState
          ),
          JmapMailboxResponse(
            mailboxes: [
              MailboxFixtures.mailboxA,
              MailboxFixtures.mailboxB,
              MailboxFixtures.mailboxC,
              MailboxFixtures.mailboxD,
            ],
            state: StateFixtures.currentMailboxState
          )
        ])
      );
    });

    test(
        'getAllMailbox SHOULD only return JmapMailboxResponse \n'
        'WHEN `getAllMailboxCache` throw an Exception \n'
        'AND getAllMailbox from JMAP has JmapMailboxResponse with `list` property is not empty',
    () async {
      when(mailboxCacheDataSourceImpl.getAllMailboxCache(accountIdFixture, userNameFixture))
        .thenThrow(Exception('Not Found Mailbox Cache'));

      when(stateDataSource.getState(accountIdFixture, userNameFixture, StateType.mailbox))
        .thenAnswer((_) async => null);

      when(mailboxDataSource.getAllMailbox(sessionFixture, accountIdFixture))
        .thenAnswer((_) async => JmapMailboxResponse(
          mailboxes: [
            MailboxFixtures.mailboxA,
            MailboxFixtures.mailboxB,
            MailboxFixtures.mailboxC,
            MailboxFixtures.mailboxD,
          ],
          state: StateFixtures.currentMailboxState
        ));

      final streamMailboxResponses = mailboxRepository.getAllMailbox(sessionFixture, accountIdFixture);

      final listMailboxResponse = await streamMailboxResponses.toList();

      expect(listMailboxResponse.length, 1);
      expect(
        listMailboxResponse,
        containsAllInOrder([
          JmapMailboxResponse(
            mailboxes: [
              MailboxFixtures.mailboxA,
              MailboxFixtures.mailboxB,
              MailboxFixtures.mailboxC,
              MailboxFixtures.mailboxD,
            ],
            state: StateFixtures.currentMailboxState
          )
        ])
      );
    });

    test(
        'getAllMailbox SHOULD return latest list mailbox is [MailboxA, MailboxB, MailboxB, MailboxC, MailboxD] \n'
        'WHEN `getAllMailboxCache` has [MailboxA, MailboxB] \n'
        'AND getAllMailbox from JMAP has JmapMailboxResponse with `list` property is [MailboxA, MailboxB, MailboxC, MailboxD]',
    () async {
      when(mailboxCacheDataSourceImpl.getAllMailboxCache(accountIdFixture, userNameFixture))
        .thenAnswer((_) async => [
          MailboxFixtures.mailboxA,
          MailboxFixtures.mailboxB,
        ]);

      when(stateDataSource.getState(accountIdFixture, userNameFixture, StateType.mailbox))
        .thenAnswer((_) async => StateFixtures.currentMailboxState);

      when(mailboxDataSource.getAllMailbox(sessionFixture, accountIdFixture))
        .thenAnswer((_) async => JmapMailboxResponse(
          mailboxes: [
            MailboxFixtures.mailboxA,
            MailboxFixtures.mailboxB,
            MailboxFixtures.mailboxC,
            MailboxFixtures.mailboxD
          ],
          state: StateFixtures.newMailboxState
        ));

      final streamMailboxResponses = mailboxRepository.getAllMailbox(sessionFixture, accountIdFixture);

      final listMailboxResponse = await streamMailboxResponses.toList();

      expect(listMailboxResponse.length, 2);
      expect(
        listMailboxResponse.last,
        equals(JmapMailboxResponse(
          mailboxes: [
            MailboxFixtures.mailboxA,
            MailboxFixtures.mailboxB,
            MailboxFixtures.mailboxC,
            MailboxFixtures.mailboxD,
          ],
          state: StateFixtures.newMailboxState
        ))
      );
    });
  });

  group('[refresh] method test', () {
    late MockMailboxDataSource networkDataSource;
    late MockMailboxCacheDataSourceImpl localDataSource;
    late MockStateDataSource refreshStateDataSource;
    late MailboxRepository refreshRepository;

    setUp(() {
      networkDataSource = MockMailboxDataSource();
      localDataSource = MockMailboxCacheDataSourceImpl();
      refreshStateDataSource = MockStateDataSource();
      refreshRepository = MailboxRepositoryImpl(
        {
          DataSourceType.network: networkDataSource,
          DataSourceType.local: localDataSource
        },
        refreshStateDataSource);
    });

    test(
        'refresh SHOULD save the Mailbox/changes cursor, not the Mailbox/get state, \n'
        'WHEN the next changes page fails',
    () async {
      when(localDataSource.getAllMailboxCache(accountIdFixture, userNameFixture))
        .thenAnswer((_) async => [MailboxFixtures.mailboxA]);

      var call = 0;
      when(networkDataSource.getChanges(any, any, any, properties: anyNamed('properties')))
        .thenAnswer((_) async {
          call++;
          if (call > 1) throw Exception('network down');
          return MailboxChangeResponse(
            created: [MailboxFixtures.mailboxB],
            newStateChanges: State('S1'),
            newStateMailbox: State('S-latest'),
            hasMoreChanges: true);
        });

      await expectLater(
        refreshRepository.refresh(sessionFixture, accountIdFixture, State('S0')),
        emitsError(isA<Exception>()));

      final saved = verify(refreshStateDataSource.saveState(any, any, captureAny))
        .captured
        .single as StateCache;
      expect(saved, StateCache(StateType.mailbox, 'S1'));
    });

    group('updated properties::', () {
      final countProperties = Properties({
        MailboxProperty.totalEmails,
        MailboxProperty.unreadEmails,
        MailboxProperty.totalThreads,
        MailboxProperty.unreadThreads,
      });

      Mailbox folder(String id, {String? name, String? parentId, Role? role, int? unread}) => Mailbox(
        id: MailboxId(Id(id)),
        name: name == null ? null : MailboxName(name),
        parentId: parentId == null ? null : MailboxId(Id(parentId)),
        role: role,
        unreadEmails: unread == null ? null : UnreadEmails(UnsignedInt(unread)));

      late Map<MailboxId, Mailbox> cache;
      late List<Properties?> askedProperties;

      /// The network answers [pages] in order, the cache keeps what it is given.
      void givenPages(List<MailboxChangeResponse> pages) {
        askedProperties = [];
        when(networkDataSource.getChanges(any, any, any, properties: anyNamed('properties')))
          .thenAnswer((invocation) async {
            askedProperties.add(invocation.namedArguments[#properties] as Properties?);
            return pages[askedProperties.length - 1];
          });
        when(localDataSource.getAllMailboxCache(any, any))
          .thenAnswer((_) async => cache.values.toList());
        when(localDataSource.update(
          any,
          any,
          updated: anyNamed('updated'),
          created: anyNamed('created'),
          destroyed: anyNamed('destroyed'),
        )).thenAnswer((invocation) async {
          final created = invocation.namedArguments[#created] as List<Mailbox>?;
          final updated = invocation.namedArguments[#updated] as List<Mailbox>?;
          for (final mailbox in [...?created, ...?updated]) {
            cache[mailbox.id!] = mailbox;
          }
        });
        when(refreshStateDataSource.saveState(any, any, any)).thenAnswer((_) async {});
        when(refreshStateDataSource.getState(any, any, any)).thenAnswer((_) async => State('last'));
      }

      Future<void> refresh() => refreshRepository
        .refresh(
          sessionFixture,
          accountIdFixture,
          State('S0'),
          properties: MailboxConstants.propertiesDefault)
        .drain<void>();

      setUp(() {
        dotenv.testLoad();
        cache = {
          MailboxId(Id('a')): folder('a', name: 'Old', parentId: 'p', role: Role('archive'), unread: 1),
        };
      });

      tearDown(dotenv.testLoad);

      test('SHOULD ask only for the updated properties and keep the others from the cache', () async {
        givenPages([
          MailboxChangeResponse(
            updated: [folder('a', unread: 5)],
            updatedProperties: countProperties,
            newStateChanges: State('S1')),
        ]);

        await refresh();

        expect(askedProperties, [null]);
        expect(cache.values, [
          folder('a', name: 'Old', parentId: 'p', role: Role('archive'), unread: 5),
        ]);
      });

      test('SHOULD replace the whole mailbox WHEN the server does not tell the updated properties', () async {
        givenPages([
          MailboxChangeResponse(
            updated: [folder('a', name: 'New', unread: 1)],
            newStateChanges: State('S1')),
        ]);

        await refresh();

        expect(askedProperties, [null]);
        expect(cache.values, [folder('a', name: 'New', unread: 1)]);
      });

      test('SHOULD keep the rename of a page WHEN the next page only updates counts', () async {
        givenPages([
          MailboxChangeResponse(
            updated: [folder('a', name: 'New', unread: 1)],
            newStateChanges: State('S1'),
            hasMoreChanges: true),
          MailboxChangeResponse(
            updated: [folder('a', unread: 5)],
            updatedProperties: countProperties,
            newStateChanges: State('S2')),
        ]);

        await refresh();

        expect(cache.values, [folder('a', name: 'New', unread: 5)]);
      });

      test('SHOULD merge counts into a mailbox created by the previous page', () async {
        givenPages([
          MailboxChangeResponse(
            created: [folder('b', name: 'Created', unread: 0)],
            newStateChanges: State('S1'),
            hasMoreChanges: true),
          MailboxChangeResponse(
            updated: [folder('b', unread: 2)],
            updatedProperties: countProperties,
            newStateChanges: State('S2')),
        ]);

        await refresh();

        expect(askedProperties, [null, null]);
        expect(cache[MailboxId(Id('b'))], folder('b', name: 'Created', unread: 2));
      });

      test('SHOULD ask again with all properties WHEN an updated mailbox is not cached', () async {
        givenPages([
          MailboxChangeResponse(
            updated: [folder('b', unread: 2)],
            updatedProperties: countProperties,
            newStateChanges: State('S1')),
          MailboxChangeResponse(
            updated: [folder('b', name: 'Missed', unread: 2)],
            updatedProperties: countProperties,
            newStateChanges: State('S1')),
        ]);

        await refresh();

        expect(askedProperties, [null, MailboxConstants.propertiesDefault]);
        expect(cache[MailboxId(Id('b'))], folder('b', name: 'Missed', unread: 2));
      });

      test('SHOULD ask again with all properties WHEN the server answers the ids only', () async {
        givenPages([
          MailboxChangeResponse(
            updated: [folder('a')],
            newStateChanges: State('S1')),
          MailboxChangeResponse(
            updated: [folder('a', name: 'New', unread: 1)],
            newStateChanges: State('S1')),
        ]);

        await refresh();

        expect(askedProperties, [null, MailboxConstants.propertiesDefault]);
        expect(cache.values, [folder('a', name: 'New', unread: 1)]);
      });

      test('SHOULD keep a local rename saved while the changes request runs', () async {
        givenPages([]);
        when(networkDataSource.getChanges(any, any, any, properties: anyNamed('properties')))
          .thenAnswer((_) async {
            cache[MailboxId(Id('a'))] = folder('a', name: 'Renamed', parentId: 'p', role: Role('archive'), unread: 1);
            return MailboxChangeResponse(
              updated: [folder('a', unread: 5)],
              updatedProperties: countProperties,
              newStateChanges: State('S1'));
          });

        await refresh();

        expect(cache.values, [
          folder('a', name: 'Renamed', parentId: 'p', role: Role('archive'), unread: 5),
        ]);
      });

      test('SHOULD ask again with all properties WHEN the server refuses the updatedProperties reference', () async {
        givenPages([]);
        final askedProperties = <Properties?>[];
        when(networkDataSource.getChanges(any, any, any, properties: anyNamed('properties')))
          .thenAnswer((invocation) async {
            final properties = invocation.namedArguments[#properties] as Properties?;
            askedProperties.add(properties);
            if (properties == null) {
              throw MethodLevelErrors(ErrorMethodResponse.invalidResultReference);
            }
            return MailboxChangeResponse(
              updated: [folder('a', name: 'New', unread: 1)],
              newStateChanges: State('S1'));
          });

        await refresh();

        expect(askedProperties, [null, MailboxConstants.propertiesDefault]);
        expect(cache.values, [folder('a', name: 'New', unread: 1)]);
      });

      test('SHOULD NOT ask again WHEN the changes request fails with another method error', () async {
        givenPages([]);
        when(networkDataSource.getChanges(any, any, any, properties: anyNamed('properties')))
          .thenThrow(MethodLevelErrors(ErrorMethodResponse.serverFail));

        await expectLater(refresh(), throwsA(isA<MethodLevelErrors>()));

        verify(networkDataSource.getChanges(any, any, any, properties: null)).called(1);
        verifyNever(networkDataSource.getChanges(any, any, any, properties: MailboxConstants.propertiesDefault));
      });

      for (final (value, expected) in [
        ('false', MailboxConstants.propertiesDefault),
        ('FALSE', MailboxConstants.propertiesDefault),
        ('', null),
        ('true', null),
        ('no', null),
      ]) {
        test('SHOULD ask for ${expected == null ? 'the updated' : 'all'} properties '
            'WHEN JMAP_UPDATED_PROPERTIES_ENABLED is "$value"', () async {
          dotenv.testLoad(mergeWith: {'JMAP_UPDATED_PROPERTIES_ENABLED': value});
          givenPages([
            MailboxChangeResponse(
              updated: [folder('a', unread: 5)],
              updatedProperties: countProperties,
              newStateChanges: State('S1')),
          ]);

          await refresh();

          expect(askedProperties, [expected]);
        });
      }
    });
  });

  group('[deleteMultipleMailbox] method test', () {
    final mailboxIdA = MailboxId(Id('A'));
    final mailboxIdB = MailboxId(Id('B'));
    final mailboxIdC = MailboxId(Id('C'));

    setUp(() {
      mailboxDataSource = MockMailboxDataSource();
      mailboxCacheDataSourceImpl = MockMailboxCacheDataSourceImpl();
      stateDataSource = MockStateDataSource();
      mailboxRepository = MailboxRepositoryImpl(
        {
          DataSourceType.network: mailboxDataSource,
          DataSourceType.local: mailboxCacheDataSourceImpl,
        },
        stateDataSource,
      );
    });

    test(
      'SHOULD call local update with all IDs as destroyed \n'
      'WHEN network returns an empty error map (all deleted)',
    () async {
      when(mailboxDataSource.deleteMultipleMailbox(sessionFixture, accountIdFixture, [mailboxIdA, mailboxIdB]))
        .thenAnswer((_) async => {});
      when(mailboxCacheDataSourceImpl.update(accountIdFixture, userNameFixture, destroyed: anyNamed('destroyed')))
        .thenAnswer((_) async {});

      await mailboxRepository.deleteMultipleMailbox(sessionFixture, accountIdFixture, [mailboxIdA, mailboxIdB]);

      verify(mailboxCacheDataSourceImpl.update(
        accountIdFixture,
        userNameFixture,
        destroyed: [mailboxIdA, mailboxIdB],
      )).called(1);
    });

    test(
      'SHOULD call local update with only successfully deleted IDs \n'
      'WHEN network returns a non-empty error map (partial failure)',
    () async {
      when(mailboxDataSource.deleteMultipleMailbox(sessionFixture, accountIdFixture, [mailboxIdA, mailboxIdB, mailboxIdC]))
        .thenAnswer((_) async => {mailboxIdB.id: SetError(ErrorType('serverFail'))});
      when(mailboxCacheDataSourceImpl.update(accountIdFixture, userNameFixture, destroyed: anyNamed('destroyed')))
        .thenAnswer((_) async {});

      await mailboxRepository.deleteMultipleMailbox(sessionFixture, accountIdFixture, [mailboxIdA, mailboxIdB, mailboxIdC]);

      verify(mailboxCacheDataSourceImpl.update(
        accountIdFixture,
        userNameFixture,
        destroyed: [mailboxIdA, mailboxIdC],
      )).called(1);
    });

    test(
      'SHOULD return the original error map \n'
      'WHEN local cache update throws',
    () async {
      final networkErrors = {
        mailboxIdB.id: SetError(ErrorType('serverFail')),
      };
      when(mailboxDataSource.deleteMultipleMailbox(sessionFixture, accountIdFixture, [mailboxIdA, mailboxIdB]))
        .thenAnswer((_) async => networkErrors);
      when(mailboxCacheDataSourceImpl.update(accountIdFixture, userNameFixture, destroyed: anyNamed('destroyed')))
        .thenThrow(Exception('cache error'));

      final result = await mailboxRepository.deleteMultipleMailbox(sessionFixture, accountIdFixture, [mailboxIdA, mailboxIdB]);

      expect(result, same(networkErrors));
      verify(mailboxCacheDataSourceImpl.update(
        accountIdFixture,
        userNameFixture,
        destroyed: [mailboxIdA],
      )).called(1);
    });

    test(
      'SHOULD NOT call local update \n'
      'WHEN all IDs are in the network error map (all failed)',
    () async {
      when(mailboxDataSource.deleteMultipleMailbox(sessionFixture, accountIdFixture, [mailboxIdA, mailboxIdB]))
        .thenAnswer((_) async => {
          mailboxIdA.id: SetError(ErrorType('serverFail')),
          mailboxIdB.id: SetError(ErrorType('serverFail')),
        });

      await mailboxRepository.deleteMultipleMailbox(sessionFixture, accountIdFixture, [mailboxIdA, mailboxIdB]);

      verifyNever(mailboxCacheDataSourceImpl.update(accountIdFixture, userNameFixture, destroyed: anyNamed('destroyed')));
    });
  });
}