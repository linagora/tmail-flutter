import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:receive_sharing_intent/receive_sharing_intent.dart';
import 'package:tmail_ui_user/main/utils/email_receive_manager.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const messagesChannel = MethodChannel('receive_sharing_intent/messages');
  const mediaEventChannel = EventChannel('receive_sharing_intent/events-media');
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  Future<void> emitSharedMediaEvent(List<Map<String, dynamic>> mediaList) async {
    final envelope =
        const StandardMethodCodec().encodeSuccessEnvelope(jsonEncode(mediaList));
    await messenger.handlePlatformMessage(mediaEventChannel.name, envelope, (_) {});
  }

  Future<void> emitSharedMediaError() async {
    final envelope = const StandardMethodCodec()
        .encodeErrorEnvelope(code: 'ERROR', message: 'platform stream failure');
    await messenger.handlePlatformMessage(mediaEventChannel.name, envelope, (_) {});
  }

  late Directory sandbox;
  late Directory temporaryRoot;
  late Directory shareCache;
  late PathProviderPlatform previousPathProvider;
  late _FakePathProviderPlatform pathProvider;

  setUp(() {
    messenger.setMockMethodCallHandler(messagesChannel, (call) async => null);
    sandbox = Directory.systemTemp.createTempSync('email_receive_manager_test');
    temporaryRoot = Directory('${sandbox.path}/cache')..createSync();
    shareCache = Directory('${temporaryRoot.path}/${ReceiveSharingIntent.androidSharedFilesFolder}')..createSync();
    previousPathProvider = PathProviderPlatform.instance;
    pathProvider = _FakePathProviderPlatform(() async => temporaryRoot.path);
    PathProviderPlatform.instance = pathProvider;
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(messagesChannel, null);
    PathProviderPlatform.instance = previousPathProvider;
    debugDefaultTargetPlatformOverride = null;
    sandbox.deleteSync(recursive: true);
  });

  Map<String, dynamic> shareJson(String path, String type, [String? mimeType]) =>
      {'path': path, 'type': type, 'mimeType': mimeType};

  String cachedCopy(String name) => (File('${shareCache.path}/$name')..writeAsStringSync('shared')).path;

  String appFile() => (File('${sandbox.path}/app_flutter/data.bin')
        ..createSync(recursive: true)
        ..writeAsStringSync('app data'))
      .path;

  Future<List<SharedMediaFile>> receive(List<Map<String, dynamic>> mediaList) async {
    final manager = EmailReceiveManager()..registerReceivingFileSharingStreamWhileAppClosed();
    await Future<void>.delayed(Duration.zero);
    await emitSharedMediaEvent(mediaList);
    await Future<void>.delayed(Duration.zero);
    return manager.pendingSharedFileInfo.value;
  }

  // The cache folder lookup stays pending until the test completes [lookup].
  Future<EmailReceiveManager> receiverWaitingOn(Completer<String?> lookup) async {
    pathProvider.temporaryPath = () => lookup.future;
    final manager = EmailReceiveManager()..registerReceivingFileSharingStreamWhileAppClosed();
    await Future<void>.delayed(Duration.zero);
    return manager;
  }

  group('EmailReceiveManager', () {
    test(
      'registerReceivingFileSharingStreamWhileAppClosed buffers a share that '
      'arrives on the live EventChannel before anyone subscribes to '
      'pendingSharedFileInfo',
      () async {
        final manager = EmailReceiveManager();

        manager.registerReceivingFileSharingStreamWhileAppClosed();
        // Let getInitialMedia's mocked round trip (empty result) settle first,
        // so it can't race with and clobber the event emitted below.
        await Future<void>.delayed(Duration.zero);

        await emitSharedMediaEvent([
          {'path': 'mailto:test@example.com', 'type': 'url'},
        ]);
        await Future<void>.delayed(Duration.zero);

        expect(manager.pendingSharedFileInfo.value, hasLength(1));
        expect(
          manager.pendingSharedFileInfo.value.first.path,
          'mailto:test@example.com',
        );
      },
    );

    test(
      'pendingSharedFileInfo replays the buffered share to a subscriber that '
      'attaches after the event already arrived',
      () async {
        final manager = EmailReceiveManager();

        manager.registerReceivingFileSharingStreamWhileAppClosed();
        await Future<void>.delayed(Duration.zero);

        await emitSharedMediaEvent([
          {'path': 'mailto:late@example.com', 'type': 'url'},
        ]);
        await Future<void>.delayed(Duration.zero);

        final received = await manager.pendingSharedFileInfo.first;

        expect(received, hasLength(1));
        expect(received.first.path, 'mailto:late@example.com');
      },
    );

    test(
      'an empty getInitialMedia result that resolves after a live share arrives '
      'must not clobber that share',
      () async {
        // Hold getInitialMedia (and reset) pending until we release the gate,
        // so the live share below is guaranteed to arrive first — reproducing a
        // warm-app share landing while startup is still settling.
        final initialMediaGate = Completer<void>();
        messenger.setMockMethodCallHandler(messagesChannel, (call) async {
          await initialMediaGate.future;
          return null; // getInitialMedia -> empty list
        });

        final manager = EmailReceiveManager();
        manager.registerReceivingFileSharingStreamWhileAppClosed();

        await emitSharedMediaEvent([
          {'path': 'mailto:warm@example.com', 'type': 'url'},
        ]);
        await Future<void>.delayed(Duration.zero);

        // Now let the empty cold-start result resolve; the guard must keep it
        // from overwriting the already-buffered live share.
        initialMediaGate.complete();
        await Future<void>.delayed(Duration.zero);

        expect(manager.pendingSharedFileInfo.value, hasLength(1));
        expect(
          manager.pendingSharedFileInfo.value.first.path,
          'mailto:warm@example.com',
        );
      },
    );

    test(
      'clearPendingFileInfo drops pending data but keeps the subject open, so a '
      'dashboard that reattaches after a teardown still receives later shares',
      () async {
        final manager = EmailReceiveManager();
        manager.registerReceivingFileSharingStreamWhileAppClosed();
        await Future<void>.delayed(Duration.zero);

        // A first dashboard consumes a share.
        await emitSharedMediaEvent([
          {'path': 'mailto:first@example.com', 'type': 'url'},
        ]);
        await Future<void>.delayed(Duration.zero);
        expect(manager.pendingSharedFileInfo.value, hasLength(1));

        // Dashboard tears down: clears the consumed share without closing the
        // subject (closing would strand the next dashboard's listener).
        final subjectBeforeClear = manager.pendingSharedFileInfo;
        manager.clearPendingFileInfo();
        expect(manager.pendingSharedFileInfo.isClosed, isFalse);
        expect(manager.pendingSharedFileInfo.value, isEmpty);

        // A new dashboard reattaches to the same, still-open subject.
        final received = <List<SharedMediaFile>>[];
        final subscription = manager.pendingSharedFileInfo.listen(received.add);

        // A later live share must reach the reattached listener.
        await emitSharedMediaEvent([
          {'path': 'mailto:second@example.com', 'type': 'url'},
        ]);
        await Future<void>.delayed(Duration.zero);

        expect(
          identical(manager.pendingSharedFileInfo, subjectBeforeClear),
          isTrue,
        );
        expect(manager.pendingSharedFileInfo.value, hasLength(1));
        expect(received.last, hasLength(1));
        expect(received.last.first.path, 'mailto:second@example.com');

        await subscription.cancel();
      },
    );

    test(
      'an error on the media EventChannel is swallowed and does not stop later '
      'shares from being delivered',
      () async {
        final manager = EmailReceiveManager();
        manager.registerReceivingFileSharingStreamWhileAppClosed();
        await Future<void>.delayed(Duration.zero);

        // An error on the platform stream must not throw or tear down the
        // subscription (cancelOnError is false).
        await emitSharedMediaError();
        await Future<void>.delayed(Duration.zero);
        expect(manager.pendingSharedFileInfo.isClosed, isFalse);

        // A subsequent valid share is still delivered after the error.
        await emitSharedMediaEvent([
          {'path': 'mailto:after-error@example.com', 'type': 'url'},
        ]);
        await Future<void>.delayed(Duration.zero);

        expect(manager.pendingSharedFileInfo.value, hasLength(1));
        expect(
          manager.pendingSharedFileInfo.value.first.path,
          'mailto:after-error@example.com',
        );
      },
    );
  });

  group('EmailReceiveManager on Android trusts only the share copies in the cache folder', () {
    setUp(() => debugDefaultTargetPlatformOverride = TargetPlatform.android);

    test('a text share naming an existing app file stays literal text', () async {
      final path = appFile();

      final received = await receive([shareJson(path, 'text', 'text/plain')]);

      expect(received.single.type, SharedMediaType.text);
      expect(received.single.path, path);
    });

    test('a file share outside the cache folder becomes unreadable', () async {
      final received = await receive([
        shareJson(cachedCopy('report.pdf'), 'file', 'application/pdf'),
        shareJson(appFile(), 'file', 'application/octet-stream'),
      ]);

      expect(received.map((file) => file.type), [SharedMediaType.file, SharedMediaType.unreadable]);
    });

    test('a file at the cache root, outside the shared files folder, becomes unreadable', () async {
      final path = (File('${temporaryRoot.path}/archive.zip')..writeAsStringSync('app data')).path;

      final received = await receive([shareJson(path, 'file', 'application/zip')]);

      expect(received.single.type, SharedMediaType.unreadable);
    });

    test('a text share naming a copy in the cache folder stays literal text', () async {
      final path = cachedCopy('invite.ics');

      final received = await receive([shareJson(path, 'text', 'text/plain')]);

      expect(received.single.type, SharedMediaType.text);
      expect(received.single.path, path);
    });

    test('a text-format file copied into the cache folder stays a file', () async {
      final path = cachedCopy('invite.ics');

      final received = await receive([shareJson(path, 'file', 'text/calendar')]);

      expect(received.single.type, SharedMediaType.file);
      expect(received.single.path, path);
    });

    test('a failed cache folder lookup trusts no file', () async {
      pathProvider.temporaryPath = () async => throw const FileSystemException('no cache');

      final received = await receive([shareJson(cachedCopy('report.pdf'), 'file', 'application/pdf')]);

      expect(received.single.type, SharedMediaType.unreadable);
    });

    test('a share after a failed cache folder lookup looks it up again', () async {
      pathProvider.temporaryPath = () async => throw const FileSystemException('no cache');
      final manager = EmailReceiveManager()..registerReceivingFileSharingStreamWhileAppClosed();
      await Future<void>.delayed(Duration.zero);
      final path = cachedCopy('report.pdf');

      await emitSharedMediaEvent([shareJson(path, 'file', 'application/pdf')]);
      await Future<void>.delayed(Duration.zero);
      expect(manager.pendingSharedFileInfo.value.single.type, SharedMediaType.unreadable);

      pathProvider.temporaryPath = () async => temporaryRoot.path;
      await emitSharedMediaEvent([shareJson(path, 'file', 'application/pdf')]);
      await Future<void>.delayed(Duration.zero);
      expect(manager.pendingSharedFileInfo.value.single.type, SharedMediaType.file);
    });

    test('shares arriving while the cache folder is looked up keep their order', () async {
      final lookup = Completer<String?>();
      final manager = await receiverWaitingOn(lookup);

      await emitSharedMediaEvent([shareJson('mailto:first@example.com', 'url')]);
      await emitSharedMediaEvent([shareJson('mailto:second@example.com', 'url')]);
      lookup.complete(temporaryRoot.path);
      await Future<void>.delayed(Duration.zero);

      expect(manager.pendingSharedFileInfo.value.single.path, 'mailto:second@example.com');
    });
  });

  group('EmailReceiveManager.discardPendingShares', () {
    setUp(() => debugDefaultTargetPlatformOverride = TargetPlatform.android);

    test('drops a share whose cache folder lookup is still running', () async {
      final lookup = Completer<String?>();
      final manager = await receiverWaitingOn(lookup);

      await emitSharedMediaEvent([shareJson(cachedCopy('report.pdf'), 'file', 'application/pdf')]);
      manager.discardPendingShares();
      lookup.complete(temporaryRoot.path);
      await Future<void>.delayed(Duration.zero);

      expect(await manager.pendingSharedFileInfo.first, isEmpty);
    });

    test('drops a cold-start share that resolves after the discard', () async {
      final initialMedia = Completer<void>();
      messenger.setMockMethodCallHandler(messagesChannel, (call) async {
        if (call.method != 'getInitialMedia') return null;
        await initialMedia.future;
        return jsonEncode([shareJson('mailto:cold@example.com', 'url')]);
      });
      final manager = EmailReceiveManager()..registerReceivingFileSharingStreamWhileAppClosed();

      manager.discardPendingShares();
      initialMedia.complete();
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);

      expect(manager.pendingSharedFileInfo.value, isEmpty);
    });

    test('keeps delivering a share that arrives after the discard', () async {
      final manager = EmailReceiveManager()..registerReceivingFileSharingStreamWhileAppClosed();
      await Future<void>.delayed(Duration.zero);

      manager.discardPendingShares();
      await emitSharedMediaEvent([shareJson(cachedCopy('report.pdf'), 'file', 'application/pdf')]);
      await Future<void>.delayed(Duration.zero);

      expect(manager.pendingSharedFileInfo.value.single.type, SharedMediaType.file);
    });

    test('clearPendingFileInfo does not drop a share still being checked', () async {
      final lookup = Completer<String?>();
      final manager = await receiverWaitingOn(lookup);

      await emitSharedMediaEvent([shareJson('mailto:kept@example.com', 'url')]);
      manager.clearPendingFileInfo();
      lookup.complete(temporaryRoot.path);
      await Future<void>.delayed(Duration.zero);

      expect(manager.pendingSharedFileInfo.value.single.path, 'mailto:kept@example.com');
    });
  });

  test('EmailReceiveManager on iOS delivers shares unchanged', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    final path = appFile();

    final received = await receive([shareJson(path, 'file', 'application/octet-stream')]);

    expect(received.single.type, SharedMediaType.file);
    expect(received.single.path, path);
  });
}

typedef _TemporaryPathLookup = Future<String?> Function();

class _FakePathProviderPlatform extends Fake with MockPlatformInterfaceMixin implements PathProviderPlatform {
  _FakePathProviderPlatform(this.temporaryPath);

  _TemporaryPathLookup temporaryPath;

  @override
  Future<String?> getTemporaryPath() => temporaryPath();
}
