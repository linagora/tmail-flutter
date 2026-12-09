
import 'dart:io';

import 'package:model/upload/file_info.dart';
import 'package:receive_sharing_intent/receive_sharing_intent.dart';
import 'package:tmail_ui_user/features/composer/presentation/extensions/file_extension.dart';

extension SharedMediaFileExtension on SharedMediaFile {
  File toFile() => File(path);

  FileInfo toFileInfo({bool? isShared}) =>
    toFile().toFileInfo(
      isInline: type == SharedMediaType.image,
      isShared: isShared,
    );

  /// Trusts [path] as a file only when it is a copy the Android share plugin
  /// made directly inside [shareCacheDirectory] (canonical). A file anywhere
  /// else becomes [SharedMediaType.unreadable]. The plugin reports every copy
  /// as a file, so text is always literal and is never looked up on disk. A
  /// null directory trusts no file.
  SharedMediaFile confinedTo(String? shareCacheDirectory) {
    switch (type) {
      case SharedMediaType.image:
      case SharedMediaType.video:
      case SharedMediaType.file:
        return _isCopiedInto(shareCacheDirectory) ? this : _withType(SharedMediaType.unreadable);
      case SharedMediaType.text:
      case SharedMediaType.url:
      case SharedMediaType.mailto:
      case SharedMediaType.unreadable:
        return this;
    }
  }

  bool _isCopiedInto(String? shareCacheDirectory) {
    if (shareCacheDirectory == null) return false;
    try {
      // Resolving first defeats `..` segments and symlinks pointing out of the folder.
      final resolvedPath = File(path).resolveSymbolicLinksSync();
      return FileSystemEntity.isFileSync(resolvedPath) &&
          File(resolvedPath).parent.path == shareCacheDirectory;
    } catch (_) {
      // Literal text, a missing file or an invalid path: never a trusted file.
      return false;
    }
  }

  SharedMediaFile _withType(SharedMediaType newType) => SharedMediaFile(
    path: path,
    type: newType,
    mimeType: mimeType,
    thumbnail: thumbnail,
    duration: duration,
    message: message,
  );
}
