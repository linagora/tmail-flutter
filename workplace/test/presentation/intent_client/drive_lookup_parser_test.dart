import 'package:flutter_test/flutter_test.dart';
import 'package:workplace/presentation/intent_client/drive_lookup_parser.dart';

void main() {
  test('maps null and file ids', () {
    expect(
      parseLookupFiles({'files': {'a': null, 'b': {'fileId': 'f'}}}),
      {'a': null, 'b': 'f'},
    );
  });

  test('rejects any other shape', () {
    for (final document in [
      null,
      <String, dynamic>{},
      {'files': 'x'},
      {'files': {'a': {'fileId': ''}}},
      {'files': {'a': 'f'}},
      {'files': {1: null}},
    ]) {
      expect(() => parseLookupFiles(document), throwsFormatException);
    }
  });
}
