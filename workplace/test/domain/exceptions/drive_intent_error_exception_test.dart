import 'package:flutter_test/flutter_test.dart';
import 'package:workplace/domain/exceptions/workplace_exceptions.dart';

void main() {
  test('the Drive error text keeps its status and message', () {
    final text = DriveIntentErrorException(message: 'quota exceeded', status: 413).toString();

    expect(text, contains('status=413'));
    expect(text, contains('message=quota exceeded'));
  });
}
