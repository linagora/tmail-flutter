import 'package:flutter_test/flutter_test.dart';
import 'package:workplace/domain/entity/drive_attachment_reference.dart';

void main() {
  DriveAttachmentReference reference({String account = 'a', String email = 'e', String blob = 'b'}) =>
      DriveAttachmentReference(accountId: account, emailId: email, blobId: blob);

  test('plain JMAP ids make a valid reference', () {
    expect(reference().isValid, isTrue);
  });

  test('an empty part, or one with a colon or a slash, is invalid', () {
    for (final part in ['', 'x:y', 'x/y']) {
      expect(reference(account: part).isValid, isFalse, reason: part);
      expect(reference(email: part).isValid, isFalse, reason: part);
      expect(reference(blob: part).isValid, isFalse, reason: part);
    }
  });

  test('the joined id may be 256 characters but no longer', () {
    // 'a:e:' is 4 characters.
    expect(reference(blob: 'b' * 252).isValid, isTrue);
    expect(reference(blob: 'b' * 253).isValid, isFalse);
  });
}
