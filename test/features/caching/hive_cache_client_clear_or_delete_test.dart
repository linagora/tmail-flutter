@TestOn('vm')

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:tmail_ui_user/features/caching/config/hive_cache_client.dart';
import 'package:tmail_ui_user/features/caching/config/hive_cache_config.dart';

const _tableName = 'ClearOrDeleteTestCache';

/// What a corrupt box file throws when Hive opens it.
final _corruptBoxError = HiveError('Wrong checksum in hive file. Box may be corrupted.');

/// Runs on the real Hive backend. Opening the box can be made to fail, which
/// is how a corrupt file shows up: every clear has to open the box first.
/// Deleting the file goes through Hive untouched unless [deleteError] is set.
class _CorruptibleCacheClient extends HiveCacheClient<String> {
  bool failOpen = false;
  Object? deleteError;
  int openAttempts = 0;
  int deleteCalls = 0;

  @override
  String get tableName => _tableName;

  @override
  Future<Box<String>> openBox() async {
    openAttempts++;
    if (failOpen) throw _corruptBoxError;
    return super.openBox();
  }

  @override
  Future<void> deleteBox({bool isolated = true}) async {
    deleteCalls++;
    if (deleteError != null) throw deleteError!;
    return super.deleteBox(isolated: isolated);
  }
}

void main() {
  late Directory cacheDir;
  late _CorruptibleCacheClient client;

  setUpAll(() async {
    cacheDir = await Directory.systemTemp.createTemp('hive_clear_or_delete');
    await HiveCacheConfig.instance.setUp(cachePath: cacheDir.path, isolated: false);
  });

  tearDownAll(() async {
    await Hive.close();
    await cacheDir.delete(recursive: true);
  });

  setUp(() async {
    client = _CorruptibleCacheClient();
    await client.insertMultipleItem({'a': 'alice', 'b': 'bob'}, isolated: false);
  });

  tearDown(() async {
    await Hive.deleteBoxFromDisk(_tableName);
  });

  test('empties the box and keeps its file when clearing works', () async {
    await client.clearAllDataOrDeleteBox(isolated: false);

    expect(await client.getAll(isolated: false), isEmpty);
    expect(await Hive.boxExists(_tableName), isTrue);
    expect(client.deleteCalls, 0);
  });

  test('deletes the box file when the box cannot be cleared, '
      'and the box comes back empty on its next open', () async {
    client.failOpen = true;

    await client.clearAllDataOrDeleteBox(isolated: false);

    expect(client.deleteCalls, 1);
    expect(await Hive.boxExists(_tableName), isFalse,
        reason: 'the data of the ended session must not stay on disk');

    client.failOpen = false;
    expect(await client.getAll(isolated: false), isEmpty);
    expect(await client.getItem('a', isolated: false), isNull);
  });

  test('deletes the file of a box that is still open', () async {
    // The box was opened by the seeding write and is still registered, which
    // is the state the app is in at logout.
    expect(Hive.isBoxOpen(_tableName), isTrue);
    client.failOpen = true;

    await client.clearAllDataOrDeleteBox(isolated: false);

    expect(Hive.isBoxOpen(_tableName), isFalse);
    expect(await Hive.boxExists(_tableName), isFalse);
  });

  test('throws the delete error when the file cannot be deleted either, '
      'so the caller knows the data is still on disk', () async {
    const deleteError = FileSystemException('Operation not permitted');
    client
      ..failOpen = true
      ..deleteError = deleteError;

    await expectLater(
      client.clearAllDataOrDeleteBox(isolated: false),
      throwsA(same(deleteError)),
    );
    expect(client.openAttempts, greaterThan(0),
        reason: 'clearing is tried before deleting');
    expect(await Hive.boxExists(_tableName), isTrue);
  });

  test('does not delete anything when clearing works but deleting would fail',
      () async {
    client.deleteError = const FileSystemException('Operation not permitted');

    await client.clearAllDataOrDeleteBox(isolated: false);

    expect(client.deleteCalls, 0);
    expect(await client.getAll(isolated: false), isEmpty);
  });
}
