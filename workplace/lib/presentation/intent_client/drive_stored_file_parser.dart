import '../../domain/entity/drive_stored_file.dart';

/// Reads a Drive file document, flat or JSON:API (`attributes`); null when it
/// carries no usable id.
DriveStoredFile? parseStoredFile(Object? document) {
  if (document is! Map) return null;
  final attributes = document['attributes'];
  final fields = attributes is Map ? attributes : document;
  final id = _text(document['_id']) ?? _text(document['id']);
  if (id == null) return null;
  return DriveStoredFile(
    fileId: id,
    name: _text(fields['name']),
    dirId: _text(fields['dir_id']),
    // Drive puts the computed path beside `attributes`, not inside it.
    path: _text(document['path']) ?? _text(fields['path']),
    size: _size(fields['size']),
  );
}

String? _text(Object? value) => value is String && value.isNotEmpty ? value : null;

int? _size(Object? value) => switch (value) {
      int() => value,
      String() => int.tryParse(value),
      _ => null,
    };
