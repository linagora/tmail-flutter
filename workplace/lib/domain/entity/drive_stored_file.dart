import 'package:equatable/equatable.dart';

/// A file as Drive reports it after an UPLOAD or a MOVE.
class DriveStoredFile with EquatableMixin {
  final String fileId;
  final String? name;
  final String? dirId;
  final String? path;
  final int? size;

  const DriveStoredFile({
    required this.fileId,
    this.name,
    this.dirId,
    this.path,
    this.size,
  });

  @override
  List<Object?> get props => [fileId, name, dirId, path, size];
}
