import 'dart:async';

import 'package:core/utils/app_logger.dart';
import 'package:core/utils/platform_info.dart';
import 'package:path_provider/path_provider.dart';
import 'package:receive_sharing_intent/receive_sharing_intent.dart';
import 'package:rxdart/rxdart.dart';
import 'package:tmail_ui_user/features/composer/presentation/extensions/list_shared_media_file_extension.dart';

class EmailReceiveManager {
  BehaviorSubject<List<SharedMediaFile>> _pendingSharedFileInfo =
    BehaviorSubject.seeded(List.empty(growable: true));
  BehaviorSubject<List<SharedMediaFile>> get pendingSharedFileInfo =>
    _pendingSharedFileInfo;

  StreamSubscription<List<SharedMediaFile>>? _mediaStreamSubscription;

  // The share plugin copies shared content into this cache sub-folder only.
  static const _sharedFilesFolder = 'shared_files';

  Future<String?>? _shareCacheDirectory;

  // Bumped on dashboard teardown, so a share still being checked then is dropped.
  int _shareGeneration = 0;

  /// Buffers both the cold-start share (app launched by an external share)
  /// and any share arriving later on the live EventChannel into
  /// [pendingSharedFileInfo], which replays its latest value to late
  /// subscribers. Must run from app start (not from the mailbox controller)
  /// so a share tapped before the user reaches the mailbox — e.g. while
  /// still on the login screen — isn't dropped: the live stream itself
  /// doesn't buffer events emitted before a listener attaches.
  void registerReceivingFileSharingStreamWhileAppClosed() {
    _mediaStreamSubscription ??= ReceiveSharingIntent.instance
      .getMediaStream()
      .listen(
        _receiveShare,
        onError: (error) {
          logWarning('EmailReceiveManager::registerReceivingFileSharingStreamWhileAppClosed::getMediaStream: Exception = $error');
        },
      );

    final generation = _shareGeneration;
    ReceiveSharingIntent.instance.getInitialMedia().then((value) {
      // A share can land on the live stream above before getInitialMedia
      // resolves. getInitialMedia returns empty on a normal (non-share) launch,
      // so applying it unconditionally would overwrite that just-arrived share
      // with an empty list. Only apply the cold-start share when non-empty.
      if (value.isNotEmpty && generation == _shareGeneration) {
        _receiveShare(value);
      }
      ReceiveSharingIntent.instance.reset();
    }).catchError((error) {
      logWarning('EmailReceiveManager::registerReceivingFileSharingStreamWhileAppClosed::getInitialMedia: Exception = $error');
    });
  }

  // Any Android app can start a share with a path of its choosing, so only
  // the copies the share plugin made in the cache folder are kept as files.
  void _receiveShare(List<SharedMediaFile> sharedMediaFiles) {
    if (!PlatformInfo.isAndroid) {
      setPendingFileInfo(sharedMediaFiles);
      return;
    }
    // Every share waits on the same future, so shares keep their arrival order.
    final lookup = _shareCacheDirectory ??= _resolveShareCacheDirectory();
    final generation = _shareGeneration;
    lookup.then((shareCacheDirectory) {
      // A failed lookup still rejects this share, but the next share retries it.
      if (shareCacheDirectory == null && identical(_shareCacheDirectory, lookup)) {
        _shareCacheDirectory = null;
      }
      if (generation != _shareGeneration) return;
      setPendingFileInfo(sharedMediaFiles.confinedTo(shareCacheDirectory));
    });
  }

  Future<String?> _resolveShareCacheDirectory() async {
    try {
      return '${(await getTemporaryDirectory()).resolveSymbolicLinksSync()}/$_sharedFilesFolder';
    } catch (error) {
      logWarning('EmailReceiveManager::_resolveShareCacheDirectory: Exception = $error');
      return null;
    }
  }

  void clearPendingFileInfo() {
    if (!_pendingSharedFileInfo.isClosed) {
      _pendingSharedFileInfo.add(List.empty(growable: true));
    }
  }

  /// Drops the buffered share and every share still being checked, so a
  /// later dashboard never opens a composer for a share received before.
  void discardPendingShares() {
    _shareGeneration++;
    clearPendingFileInfo();
  }

  void setPendingFileInfo(List<SharedMediaFile> list) {
    _clearPendingFileInfo();
    _pendingSharedFileInfo.add(list);
  }

  void _clearPendingFileInfo() {
    if(_pendingSharedFileInfo.isClosed) {
      _pendingSharedFileInfo = BehaviorSubject.seeded(List.empty(growable: true));
    } else {
      _pendingSharedFileInfo.add(List.empty(growable: true));
    }
  }
}