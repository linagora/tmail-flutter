import 'package:flutter_test/flutter_test.dart';
import 'package:workplace/presentation/mixin/drive_intent_message_channel.dart';

void main() {
  group('DriveIntentMessageChannel.originOf', () {
    test('strips the trailing slash', () {
      expect(DriveIntentMessageChannel.originOf('https://d.example/'), 'https://d.example');
    });

    test('keeps an origin without a trailing slash', () {
      expect(DriveIntentMessageChannel.originOf('https://d.example'), 'https://d.example');
    });

    test('keeps the opaque origin null', () {
      expect(DriveIntentMessageChannel.originOf('null'), 'null');
    });
  });
}
