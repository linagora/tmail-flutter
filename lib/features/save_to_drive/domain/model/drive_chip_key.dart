import 'package:equatable/equatable.dart';

/// One file's chip: its email, its blob, and whether the shown email has the keyword.
class DriveChipKey with EquatableMixin {
  final String emailKey;
  final String blobId;
  final bool hasKeyword;

  const DriveChipKey({
    required this.emailKey,
    required this.blobId,
    this.hasKeyword = false,
  });

  @override
  List<Object?> get props => [emailKey, blobId, hasKeyword];
}
