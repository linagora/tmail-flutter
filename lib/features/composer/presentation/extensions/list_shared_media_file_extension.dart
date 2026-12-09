
import 'package:model/upload/file_info.dart';
import 'package:receive_sharing_intent/receive_sharing_intent.dart';
import 'package:tmail_ui_user/features/composer/presentation/extensions/shared_media_file_extension.dart';

const _attachableTypes = {
  SharedMediaType.image,
  SharedMediaType.video,
  SharedMediaType.file,
};

const _bodyTypes = {
  SharedMediaType.text,
  SharedMediaType.url,
};

extension ListSharedMediaFileExtension on List<SharedMediaFile> {
  List<FileInfo> toListFileInfo({bool? isShared}) => map((sharedMediaFile) => sharedMediaFile.toFileInfo(isShared: isShared)).toList();

  int get unreadableCount => where((file) => file.type == SharedMediaType.unreadable).length;

  List<SharedMediaFile> confinedTo(String? shareCacheDirectory) =>
    map((sharedMediaFile) => sharedMediaFile.confinedTo(shareCacheDirectory)).toList();

  List<SharedMediaFile> get attachableFiles => where((file) => _attachableTypes.contains(file.type)).toList();

  String get sharedText => where((file) => _bodyTypes.contains(file.type))
    .map((file) => file.path.trim())
    .where((text) => text.isNotEmpty)
    .join('\n');

  List<SharedMediaFile> get readableFiles => where((file) => file.type != SharedMediaType.unreadable).toList();
}
