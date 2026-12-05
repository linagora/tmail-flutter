import 'package:equatable/equatable.dart';

/// The `io.cozy.mails.attachments` reference Drive keeps on a saved file, so
/// the same blob is recognised as saved on any device.
class DriveAttachmentReference with EquatableMixin {
  static const type = 'io.cozy.mails.attachments';
  static const _maxIdLength = 256;

  final String accountId;
  final String emailId;
  final String blobId;

  const DriveAttachmentReference({
    required this.accountId,
    required this.emailId,
    required this.blobId,
  });

  String get id => '$accountId:$emailId:$blobId';

  /// Parts are joined by `:` and the id rides in a URL path: a part with
  /// either character, or an empty one, would make the reference ambiguous.
  bool get isValid =>
      [accountId, emailId, blobId].every(_isValidPart) &&
      id.length <= _maxIdLength;

  Map<String, dynamic> toJson() => {'type': type, 'id': id};

  static bool _isValidPart(String part) =>
      part.isNotEmpty && !part.contains(':') && !part.contains('/');

  @override
  List<Object?> get props => [accountId, emailId, blobId];
}
