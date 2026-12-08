import 'package:core/utils/file_utils.dart';
import 'package:core/utils/platform_info.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/core/user_name.dart';
import 'package:model/extensions/session_extension.dart';
import 'package:tmail_ui_user/features/caching/clients/composer_hive_cache_client.dart';
import 'package:tmail_ui_user/features/caching/clients/email_cache_client.dart';
import 'package:tmail_ui_user/features/caching/clients/fcm_cache_client.dart';
import 'package:tmail_ui_user/features/caching/clients/mailbox_cache_client.dart';
import 'package:tmail_ui_user/features/caching/clients/new_email_hive_cache_client.dart';
import 'package:tmail_ui_user/features/caching/clients/opened_email_hive_cache_client.dart';
import 'package:tmail_ui_user/features/caching/clients/sending_email_hive_cache_client.dart';
import 'package:tmail_ui_user/features/caching/clients/state_cache_client.dart';
import 'package:tmail_ui_user/features/caching/config/hive_cache_client.dart';
import 'package:tmail_ui_user/features/caching/utils/cache_account_key.dart';
import 'package:tmail_ui_user/features/caching/utils/cache_utils.dart';
import 'package:tmail_ui_user/features/delegation/data/datasource/ended_delegation_store_impl.dart';
import 'package:tmail_ui_user/features/delegation/domain/state/cleanup_ended_delegations_state.dart';
import 'package:tmail_ui_user/features/delegation/domain/usecases/cleanup_ended_delegations_interactor.dart';
import 'package:tmail_ui_user/features/mailbox/data/model/mailbox_cache.dart';
import 'package:tmail_ui_user/features/mailbox/data/model/state_cache.dart';
import 'package:tmail_ui_user/features/offline_mode/model/detailed_email_hive_cache.dart';
import 'package:tmail_ui_user/features/offline_mode/model/sending_email_hive_cache.dart';
import 'package:tmail_ui_user/features/thread/data/model/email_cache.dart';
import 'package:tmail_ui_user/features/push_notification/data/keychain/keychain_sharing_manager.dart';
import 'package:tmail_ui_user/features/push_notification/data/keychain/keychain_sharing_session.dart';

import '../../../../fixtures/delegation_fixtures.dart';

void main() {
  setUpAll(() {
    // The plugin singleton binds its platform on first use, an iOS test run first would leave Android unbound.
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    FlutterLocalNotificationsPlugin();
    debugDefaultTargetPlatformOverride = null;
  });

  TestWidgetsFlutterBinding.ensureInitialized();

  group('EndedDelegationStoreImpl.delete', () {
    test(
      'a failed box delete is left out of the deleted accounts and the lost count',
      () async {
        final rig = _Rig();
        final session = DelegationFixtures.session();
        final gone = DelegationFixtures.unknownAccountId;
        final user = session.username.value;
        rig.mailbox.memory.items[TupleKey('box', gone.id.value, user).encodeKey] = null;
        rig.sending.memory.items[TupleKey('out', gone.id.value, user).encodeKey] = null;
        rig.mailbox.memory.deleteError = StateError(gone.id.value);

        expect((await rig.store.describe(session.username, gone)).lostCount, 1);
        final cleaned =
            (await CleanupEndedDelegationsInteractor(rig.store).execute(
                  session: session,
                  fromCache: false,
                )).getOrElse(() => throw StateError('failure'))
                as CleanupEndedDelegationsSuccess;

        expect(cleaned.deletedAccountIds, isEmpty);
        expect(cleaned.lostCount, 0);
        await expectLater(
          rig.store.delete(
            userName: session.username,
            personalAccountId: session.accountId,
            accountId: gone,
          ),
          throwsA(
            isA<StateError>().having(
              (error) => error.message,
              'message',
              'EndedDelegationStoreImpl::delete: 1 failed',
            ),
          ),
        );
      },
    );

    test(
      'unsent mail removed by a failed cleanup is still reported once the retry succeeds',
      () async {
        final rig = _Rig();
        final session = DelegationFixtures.session();
        final gone = DelegationFixtures.unknownAccountId;
        final user = session.username.value;
        rig.mailbox.memory.items[TupleKey('box', gone.id.value, user).encodeKey] = null;
        rig.sending.memory.items[TupleKey('out', gone.id.value, user).encodeKey] = null;
        rig.mailbox.memory.deleteError = StateError(gone.id.value);
        final interactor = CleanupEndedDelegationsInteractor(rig.store);

        Future<int> run() async => ((await interactor.execute(
              session: session,
              fromCache: false,
            )).getOrElse(() => throw StateError('failure'))
                as CleanupEndedDelegationsSuccess)
            .lostCount;

        final first = await run();
        rig.mailbox.memory.deleteError = null;
        final second = await run();

        expect(first + second, 1);
      },
    );

    group('on Android', () {
      const channel = MethodChannel('dexterous.com/flutter/local_notifications');
      late List<Map<String, Object?>> active;
      late List<Object?> cancels;

      setUp(() {
        debugDefaultTargetPlatformOverride = TargetPlatform.android;
        cancels = [];
        active = [
          {'id': 1, 'groupKey': 'user', 'tag': 'acc'},
          {'id': 'user'.hashCode, 'groupKey': 'user'},
        ];
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'getActiveNotifications') return active;
          if (call.method == 'cancel') {
            cancels.add(call.arguments);
            active = active.where((notification) => notification['id'] != (call.arguments as Map)['id']).toList();
          }
          return null;
        });
      });

      tearDown(() {
        debugDefaultTargetPlatformOverride = null;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, null);
      });

      test('removes the tagged notifications of the ended mailbox and the summary they leave alone', () async {
        await _Rig().store.delete(
          userName: UserName('user'),
          personalAccountId: AccountId(Id('personal')),
          accountId: AccountId(Id('acc')),
        );

        expect(cancels, [
          {'id': 1, 'tag': 'acc'},
          {'id': 'user'.hashCode, 'tag': null},
        ]);
      });

      test('SHOULD NOT remove the summary while a notification of my own mailbox is still under it', () async {
        active.add({'id': 2, 'groupKey': 'user'});

        await _Rig().store.delete(
          userName: UserName('user'),
          personalAccountId: AccountId(Id('personal')),
          accountId: AccountId(Id('acc')),
        );

        expect(cancels, [{'id': 1, 'tag': 'acc'}]);
      });
    });

    group('on iOS', () {
      const channel = MethodChannel('notification_interaction_channel');
      late List<MethodCall> calls;

      setUp(() {
        debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
        calls = [];
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, (call) async => calls.add(call));
      });

      tearDown(() {
        debugDefaultTargetPlatformOverride = null;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null);
      });

      test('removes the notifications the NSE showed for the ended mailbox', () async {
        await _Rig().store.delete(
          userName: UserName('user'),
          personalAccountId: AccountId(Id('personal')),
          accountId: AccountId(Id('acc')),
        );

        expect(calls.map((call) => [call.method, call.arguments]), [
          ['remove_delivered_notifications_of_account', {'account_id': 'acc'}],
        ]);
      });

      test('SHOULD NOT remove the notifications once the account is listed again during the snapshot delete', () async {
        final composer = _ComposerBox(_Memory());

        await _Rig(composer: composer).store.delete(
          userName: UserName('user'),
          personalAccountId: AccountId(Id('personal')),
          accountId: AccountId(Id('acc')),
          isListedAgain: () => composer.deletes == 2,
        );

        expect(calls, isEmpty);
      });

      test('SHOULD NOT remove the notifications while a box delete failed', () async {
        final rig = _Rig();
        rig.mailbox.memory.items[TupleKey('box', 'acc', 'user').encodeKey] = null;
        rig.mailbox.memory.deleteError = StateError('acc');

        await expectLater(
          rig.store.delete(
            userName: UserName('user'),
            personalAccountId: AccountId(Id('personal')),
            accountId: AccountId(Id('acc')),
          ),
          throwsStateError,
        );

        expect(calls, isEmpty);
      });
    });

    test(
      'a username that only continues this one is neither read nor deleted',
      () async {
        final rig = _Rig();
        const user = 'user';
        const account = 'acc';
        final mine = TupleKey('email-1', account, user).encodeKey;
        final other = TupleKey('email-2', account, 'user2').encodeKey;
        rig.opened.memory.items[mine] = DetailedEmailHiveCache(
          emailId: 'email-1',
          timeSaved: DateTime.utc(2026),
          emailContentPath: 'opened-body',
        );
        rig.opened.memory.items[other] = DetailedEmailHiveCache(
          emailId: 'email-2',
          timeSaved: DateTime.utc(2026),
          emailContentPath: 'other-body',
        );

        await rig.store.delete(
          userName: UserName(user),
          personalAccountId: AccountId(Id('personal')),
          accountId: AccountId(Id(account)),
        );

        expect(rig.files.deleted, ['opened-body']);
        expect(rig.opened.memory.items.containsKey(mine), isFalse);
        expect(rig.opened.memory.items.containsKey(other), isTrue);
      },
    );

    test(
      'a list row whose username only continues this one is not named',
      () async {
        final rig = _Rig();
        const user = 'user';
        const account = 'acc';
        rig.email.memory.items[TupleKey('email-1', account, user).encodeKey] =
            EmailCache('email-1');
        rig.email.memory.items[
                TupleKey('email-2', account, 'user2').encodeKey] =
            EmailCache('email-2');

        final ids = await rig.store.notificationEmailIds(
          UserName(user),
          AccountId(Id(account)),
        );

        expect(ids, {'email-1'});
      },
    );

    test(
      'keeps content rows when a file delete fails and clears them on the retry',
      () async {
        final rig = _Rig();
        const user = 'user';
        const account = 'acc';
        final openedKey = TupleKey('email-1', account, user).encodeKey;
        final newKey = TupleKey('email-2', account, user).encodeKey;
        rig.opened.memory.items[openedKey] = DetailedEmailHiveCache(
          emailId: 'email-1',
          timeSaved: DateTime.utc(2026),
          emailContentPath: 'opened-body',
        );
        rig.fresh.memory.items[newKey] = DetailedEmailHiveCache(
          emailId: 'email-2',
          timeSaved: DateTime.utc(2026),
          emailContentPath: 'new-body',
        );
        for (final box in rig.otherBoxes) {
          box.items[TupleKey('item', account, user).encodeKey] = null;
        }
        rig.files.fail = true;

        await expectLater(
          rig.store.delete(
            userName: UserName(user),
            personalAccountId: AccountId(Id('personal')),
            accountId: AccountId(Id(account)),
          ),
          throwsA(
            isA<StateError>().having(
              (error) => error.message,
              'message',
              'EndedDelegationStoreImpl::delete: 2 failed',
            ),
          ),
        );
        expect(rig.files.deleted, isEmpty);
        expect(rig.opened.memory.items.containsKey(openedKey), isTrue);
        expect(rig.fresh.memory.items.containsKey(newKey), isTrue);
        expect(rig.sending.memory.items, isNotEmpty);
        for (final box in [
          rig.mailbox.memory,
          rig.email.memory,
          rig.state.memory,
          rig.fcm.memory,
        ]) {
          expect(box.items, isEmpty);
        }

        rig.files.fail = false;
        await rig.store.delete(
          userName: UserName(user),
          personalAccountId: AccountId(Id('personal')),
          accountId: AccountId(Id(account)),
        );

        expect(rig.files.deleted, ['opened-body', 'new-body']);
        expect(rig.opened.memory.items, isEmpty);
        expect(rig.fresh.memory.items, isEmpty);
        expect(rig.sending.memory.items, isEmpty);
      },
    );

    for (final (moment, listedAgain, keepsUnsent, keepsSnapshot, keepsWebDraft)
        in <(String, bool Function(_Rig, _ComposerBox), bool, bool, bool)>[
      ('before its delete', (_, _) => true, true, true, true),
      ('once its unsent mail is deleted', (rig, _) => rig.sending.memory.items.isEmpty, false, true, true),
      ('once its stored composer snapshots are deleted', (_, composer) => composer.deletes == 2, false, false, true),
      ('never', (_, _) => false, false, false, false),
    ]) {
      test('keeps unsent mail: $keepsUnsent, the composer snapshot: $keepsSnapshot and the web draft: $keepsWebDraft, when the account is listed again $moment', () async {
        PlatformInfo.isTestingForWeb = true;
        addTearDown(() => PlatformInfo.isTestingForWeb = false);
        final composer = _ComposerBox(_Memory());
        final web = _Session();
        final rig = _Rig(composer: composer, session: web);
        const user = 'user';
        const account = 'acc';
        composer.memory.items[TupleKey('c1', account, user).encodeKey] = 'draft';
        rig.sending.memory.items[TupleKey('out', account, user).encodeKey] = null;
        web.items['reopenComposerBrowser|$account|$user|c1'] = 'draft';

        await rig.store.delete(
          userName: UserName(user),
          personalAccountId: AccountId(Id('personal')),
          accountId: AccountId(Id(account)),
          isListedAgain: () => listedAgain(rig, composer),
        );

        expect(composer.memory.items.isNotEmpty, keepsSnapshot);
        expect(rig.sending.memory.items.isNotEmpty, keepsUnsent);
        expect(web.items.isNotEmpty, keepsWebDraft);
      });
    }

    test(
      'a composer client registered later is still counted and deleted',
      () async {
        final composer = _ComposerBox(_Memory());
        ComposerHiveCacheClient? current;
        final rig = _Rig(readComposer: () => current);
        const user = 'user';
        const account = 'acc';
        composer.memory.items[TupleKey('c1', account, user).encodeKey] =
            'draft';
        current = composer;

        expect(
          (await rig.store.describe(
            UserName(user),
            AccountId(Id(account)),
          )).draftCount,
          1,
        );

        await rig.store.delete(
          userName: UserName(user),
          personalAccountId: AccountId(Id('personal')),
          accountId: AccountId(Id(account)),
        );

        expect(composer.memory.items, isEmpty);
      },
    );

    test('keeps a composer snapshot saved once the account is listed again while its keys are read', () async {
      final composer = _ComposerBox(_Memory());
      final rig = _Rig(composer: composer);
      const user = 'user';
      const account = 'acc';
      final snapshotKey = TupleKey('composer', account, user).encodeKey;
      composer.memory.items[snapshotKey] = 'old draft';
      var listedAgain = false;
      composer.onKeysRead = () {
        listedAgain = true;
        composer.memory.items[snapshotKey] = 'new draft';
      };

      await rig.store.delete(
        userName: UserName(user),
        personalAccountId: AccountId(Id('personal')),
        accountId: AccountId(Id(account)),
        isListedAgain: () => listedAgain,
      );

      expect(composer.memory.items[snapshotKey], 'new draft');
    });

    test('a failed box delete leaves the web draft for the retry', () async {
      PlatformInfo.isTestingForWeb = true;
      try {
        final session = DelegationFixtures.session();
        final gone = DelegationFixtures.unknownAccountId;
        final user = session.username.value;
        final web = _Session();
        web.items['reopenComposerBrowser|${gone.id.value}|$user|c1'] = 'draft';
        final rig = _Rig(session: web);
        rig.mailbox.memory.items[TupleKey('box', gone.id.value, user).encodeKey] =
            null;
        rig.mailbox.memory.deleteError = StateError('box');

        await expectLater(
          rig.store.delete(
            userName: session.username,
            personalAccountId: session.accountId,
            accountId: gone,
          ),
          throwsA(isA<StateError>()),
        );
        expect(web.items, isNotEmpty);

        rig.mailbox.memory.deleteError = null;
        await rig.store.delete(
          userName: session.username,
          personalAccountId: session.accountId,
          accountId: gone,
        );

        expect(web.items, isEmpty);
      } finally {
        PlatformInfo.isTestingForWeb = false;
      }
    });

    test('keeps content rows when reading them fails', () async {
      final rig = _Rig();
      const user = 'user';
      const account = 'acc';
      final openedKey = TupleKey('email-1', account, user).encodeKey;
      final newKey = TupleKey('email-2', account, user).encodeKey;
      rig.opened.memory.items[openedKey] = DetailedEmailHiveCache(
        emailId: 'email-1',
        timeSaved: DateTime.utc(2026),
        emailContentPath: 'opened-body',
      );
      rig.fresh.memory.items[newKey] = DetailedEmailHiveCache(
        emailId: 'email-2',
        timeSaved: DateTime.utc(2026),
        emailContentPath: 'new-body',
      );
      rig.opened.memory.readError = StateError('read');
      rig.mailbox.memory.items[TupleKey('box', account, user).encodeKey] = null;

      await expectLater(
        rig.store.delete(
          userName: UserName(user),
          personalAccountId: AccountId(Id('personal')),
          accountId: AccountId(Id(account)),
        ),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            'EndedDelegationStoreImpl::delete: 1 failed',
          ),
        ),
      );

      expect(rig.opened.memory.items.containsKey(openedKey), isTrue);
      expect(rig.fresh.memory.items.containsKey(newKey), isTrue);
      expect(rig.mailbox.memory.items, isEmpty);
      expect(rig.files.deleted, ['new-body']);
    });
  });

  group('EndedDelegationStoreImpl session storage', () {
    const user = 'alice';
    const delegated = 'delegated';
    const personal = 'personal';
    final userName = UserName(user);
    final delegatedId = AccountId(Id(delegated));
    final personalId = AccountId(Id(personal));

    tearDown(() => PlatformInfo.isTestingForWeb = false);

    test(
      'web keys throw: removeDelegatedComposerSnapshots still deletes hive snapshots',
      () async {
        PlatformInfo.isTestingForWeb = true;
        final composer = _ComposerBox(_Memory());
        final hiveKey = TupleKey('c1', delegated, user).encodeKey;
        composer.memory.items[hiveKey] = 'draft';
        final session = _Session()..failRead = true;
        final rig = _Rig(composer: composer, session: session);

        expect((await rig.store.describe(userName, delegatedId)).draftCount, 1);
        await rig.store.removeDelegatedComposerSnapshots(
          userName: userName,
          personalAccountId: personalId,
        );

        expect(composer.memory.items.containsKey(hiveKey), isFalse);
      },
    );

    test('web keys throw: storedAccountIds returns hive ids', () async {
      PlatformInfo.isTestingForWeb = true;
      final rig = _Rig(session: _Session()..failRead = true);
      rig.mailbox.memory.items[TupleKey('box', delegated, user).encodeKey] =
          null;

      final ids = await rig.store.storedAccountIds(
        userName: userName,
        personalAccountId: personalId,
      );

      expect(ids, {delegatedId});
    });

    test(
      'web storage removes the delegated composer key and keeps the personal one',
      () async {
        PlatformInfo.isTestingForWeb = true;
        final session = _Session();
        const delegatedKey = 'reopenComposerBrowser|$delegated|$user|c1';
        const personalKey = 'reopenComposerBrowser|$personal|$user|c2';
        session.items[delegatedKey] = 'draft';
        session.items[personalKey] = 'draft';
        final rig = _Rig(session: session);

        await rig.store.removeDelegatedComposerSnapshots(
          userName: userName,
          personalAccountId: personalId,
        );

        expect(session.items.containsKey(delegatedKey), isFalse);
        expect(session.items.containsKey(personalKey), isTrue);
      },
    );

    test(
      'web storage keeps a composer key whose username only extends this one',
      () async {
        PlatformInfo.isTestingForWeb = true;
        final session = _Session();
        const otherKey = 'reopenComposerBrowser|acc|user2|c1';
        session.items[otherKey] = 'draft';
        final rig = _Rig(session: session);

        await rig.store.removeDelegatedComposerSnapshots(
          userName: UserName('user'),
          personalAccountId: personalId,
        );

        expect(session.items.containsKey(otherKey), isTrue);
        expect(session.removes, 0);
      },
    );

    test(
      'web remove throw on one key: removeDelegatedComposerSnapshots completes',
      () async {
        PlatformInfo.isTestingForWeb = true;
        final session = _Session()..failRemove = true;
        const key = 'reopenComposerBrowser|$delegated|$user|c1';
        session.items[key] = 'draft';
        final rig = _Rig(session: session);

        await rig.store.removeDelegatedComposerSnapshots(
          userName: userName,
          personalAccountId: personalId,
        );

        expect(session.removes, 1);
      },
    );

    test('non-web never reads session storage', () async {
      PlatformInfo.isTestingForWeb = false;
      final session = _Session();
      final rig = _Rig(session: session);

      await rig.store.storedAccountIds(
        userName: userName,
        personalAccountId: personalId,
      );
      await rig.store.describe(userName, delegatedId);
      await rig.store.removeDelegatedComposerSnapshots(
        userName: userName,
        personalAccountId: personalId,
      );
      await rig.store.delete(
        userName: userName,
        personalAccountId: personalId,
        accountId: delegatedId,
      );

      expect(session.reads, 0);
      expect(session.removes, 0);
    });
  });
}

class _Rig {
  _Rig({
    _ComposerBox? composer,
    ComposerHiveCacheClient? Function()? readComposer,
    _Session? session,
  }) : mailbox = _MailboxBox(_Memory()),
       email = _EmailBox(_Memory()),
       state = _StateBox(_Memory()),
       opened = _OpenedBox(_Memory()),
       fresh = _NewBox(_Memory()),
       sending = _SendingBox(_Memory()),
       fcm = _FcmBox(_Memory()),
       files = _Files() {
    store = EndedDelegationStoreImpl(
      mailboxCacheClient: mailbox,
      emailCacheClient: email,
      stateCacheClient: state,
      newEmailCacheClient: fresh,
      openedEmailCacheClient: opened,
      sendingEmailCacheClient: sending,
      fcmCacheClient: fcm,
      keychainSharingManager: _Keychain(),
      fileUtils: files,
      composerHiveCacheClient: readComposer ?? (() => composer),
      sessionStorageKeys: session?.read,
      sessionStorageRemove: session?.remove,
    );
  }

  final _MailboxBox mailbox;
  final _EmailBox email;
  final _StateBox state;
  final _OpenedBox opened;
  final _NewBox fresh;
  final _SendingBox sending;
  final _FcmBox fcm;
  final _Files files;
  late final EndedDelegationStoreImpl store;

  List<_Memory> get otherBoxes => [
    mailbox.memory,
    email.memory,
    state.memory,
    sending.memory,
    fcm.memory,
  ];
}

class _Memory {
  final items = <String, Object?>{};
  Object? deleteError;
  Object? readError;

  Future<Set<String>> accountIds(String userName) async {
    final ids = <String>{};
    for (final key in items.keys) {
      final decoded = CacheAccountKey.tryDecode(key);
      if (decoded == null) continue;
      final accountId = CacheAccountKey.accountIdOf(decoded, userName);
      if (accountId != null) ids.add(accountId);
    }
    return ids;
  }

  Future<void> deleteKeys(List<String> keys) async {
    if (deleteError != null) throw deleteError!;
    keys.forEach(items.remove);
  }
}

mixin _KeyedMemory<T> on HiveCacheClient<T> {
  _Memory get memory;

  @override
  Future<Set<String>> accountIdsForUser(String userName) =>
      memory.accountIds(userName);

  @override
  Future<void> deleteMultipleItem(List<String> listKey, {bool isolated = true}) =>
      memory.deleteKeys(listKey);

  @override
  Future<List<String>> encodedKeys({bool isolated = true}) async =>
      memory.items.keys.toList();

  @override
  Future<Map<String, T>> getMapItems({bool isolated = true}) async {
    final error = memory.readError;
    if (error != null) throw error;
    return {
      for (final entry in memory.items.entries) entry.key: entry.value as T,
    };
  }
}

class _MailboxBox extends MailboxCacheClient with _KeyedMemory<MailboxCache> {
  _MailboxBox(this.memory);

  @override
  final _Memory memory;
}

class _EmailBox extends EmailCacheClient with _KeyedMemory<EmailCache> {
  _EmailBox(this.memory);

  @override
  final _Memory memory;
}

class _StateBox extends StateCacheClient with _KeyedMemory<StateCache> {
  _StateBox(this.memory);

  @override
  final _Memory memory;
}

class _OpenedBox extends OpenedEmailHiveCacheClient
    with _KeyedMemory<DetailedEmailHiveCache> {
  _OpenedBox(this.memory);

  @override
  final _Memory memory;
}

class _NewBox extends NewEmailHiveCacheClient
    with _KeyedMemory<DetailedEmailHiveCache> {
  _NewBox(this.memory);

  @override
  final _Memory memory;
}

class _SendingBox extends SendingEmailHiveCacheClient
    with _KeyedMemory<SendingEmailHiveCache> {
  _SendingBox(this.memory);

  @override
  final _Memory memory;
}

class _FcmBox extends FcmCacheClient with _KeyedMemory<String> {
  _FcmBox(this.memory);

  @override
  final _Memory memory;
}

class _ComposerBox extends ComposerHiveCacheClient with _KeyedMemory<String> {
  _ComposerBox(this.memory);

  @override
  final _Memory memory;

  var deletes = 0;
  void Function()? onKeysRead;

  @override
  Future<void> deleteKeysForAccountUnless(
    String accountId,
    String userName,
    KeyDeleteCancelled cancelled,
  ) {
    deletes++;
    return super.deleteKeysForAccountUnless(accountId, userName, cancelled);
  }

  @override
  Future<List<String>> encodedKeys({bool isolated = true}) async {
    final keys = await super.encodedKeys(isolated: isolated);
    onKeysRead?.call();
    return keys;
  }
}

class _Session {
  final items = <String, String>{};
  var failRead = false;
  var failRemove = false;
  var reads = 0;
  var removes = 0;

  Iterable<String> read() {
    reads++;
    if (failRead) throw StateError('blocked');
    return items.keys;
  }

  void remove(String key) {
    removes++;
    if (failRemove) throw StateError('blocked');
    items.remove(key);
  }
}

class _Files extends Fake implements FileUtils {
  final deleted = <String>[];
  var fail = false;

  @override
  Future<void> deleteFile(String filePath) async {
    if (fail) throw StateError('disk');
    deleted.add(filePath);
  }
}

class _Keychain extends Fake implements KeychainSharingManager {
  @override
  Future<KeychainSharingSession?> getSharingSession(
    AccountId accountId,
  ) async => null;
}
