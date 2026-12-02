import 'package:core/utils/app_logger.dart';
import 'package:workplace/domain/entity/drive_document.dart';

/// Picked documents from a PICK `done` payload; malformed, negative-size and
/// non-http(s) entries are skipped. A payload that is neither absent nor a
/// list is malformed as a whole and throws [FormatException].
List<DriveDocument> parseDrivePickDocuments(Object? document) {
  if (document != null && document is! List) {
    throw const FormatException('PICK done payload is not a list');
  }
  final raw = document as List? ?? const [];
  final documents = <DriveDocument>[];
  for (final entry in raw) {
    final doc = _tryParseDocument(entry);
    if (doc != null) documents.add(doc);
  }
  return documents;
}

DriveDocument? _tryParseDocument(dynamic entry) {
  try {
    final doc = DriveDocument.fromJson(entry as Map<String, dynamic>);
    if (doc.size < 0) {
      log('driveIntent: skipping doc ${doc.id} with negative size ${doc.size}');
      return null;
    }
    if (_hasUnsafeUrl(doc)) {
      log('driveIntent: skipping doc ${doc.id} with non-http(s) URL scheme');
      return null;
    }
    return doc;
  } catch (err) {
    log('driveIntent: skipping malformed document entry: $err');
    return null;
  }
}

bool _hasUnsafeUrl(DriveDocument doc) {
  for (final uri in [doc.sharingLink, doc.downloadLink]) {
    if (uri == null) continue;
    if (uri.scheme != 'http' && uri.scheme != 'https') return true;
  }
  return false;
}
