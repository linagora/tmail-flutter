/// Reads the `done` document of a LOOKUP: `{files: {refId: null | {fileId}}}`.
/// Throws [FormatException] for any other shape, so the chunk counts as unanswered.
Map<String, String?> parseLookupFiles(Object? document) {
  final files = document is Map ? document['files'] : null;
  if (files is! Map) {
    throw const FormatException('LOOKUP result has no files map');
  }
  return {
    for (final entry in files.entries)
      _refId(entry.key): _fileId(entry.value),
  };
}

String _refId(Object? key) {
  if (key is String) return key;
  throw const FormatException('LOOKUP reference id is not a string');
}

String? _fileId(Object? value) {
  if (value == null) return null;
  final fileId = value is Map ? value['fileId'] : null;
  if (fileId is String && fileId.isNotEmpty) return fileId;
  throw const FormatException('LOOKUP entry has no fileId');
}
