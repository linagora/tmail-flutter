import 'package:flutter_test/flutter_test.dart';
import 'package:workplace/presentation/intent_client/live_drive_web_views.dart';

void main() {
  group('LiveDriveWebViews', () {
    tearDown(LiveDriveWebViews.closeAll);

    test('closeAll calls every closer once', () async {
      final calls = <String>[];
      Future<void> closeFirst() async => calls.add('first');
      Future<void> closeSecond() async => calls.add('second');

      LiveDriveWebViews.add(closeFirst);
      LiveDriveWebViews.add(closeFirst);
      LiveDriveWebViews.add(closeSecond);
      await LiveDriveWebViews.closeAll();

      expect(calls, unorderedEquals(['first', 'second']));
    });

    test('a throwing closer does not stop others', () async {
      var closed = false;
      LiveDriveWebViews.add(() => throw StateError('close failed'));
      LiveDriveWebViews.add(() async {
        closed = true;
      });

      await LiveDriveWebViews.closeAll();

      expect(closed, isTrue);
    });

    test('a removed closer is not called', () async {
      var closed = false;
      Future<void> close() async {
        closed = true;
      }

      LiveDriveWebViews.add(close);
      LiveDriveWebViews.remove(close);
      await LiveDriveWebViews.closeAll();

      expect(closed, isFalse);
    });

    test('closeAll empties the set so a second call is a no-op', () async {
      var closeCount = 0;
      LiveDriveWebViews.add(() async {
        closeCount++;
      });

      await LiveDriveWebViews.closeAll();
      expect(closeCount, 1);

      await LiveDriveWebViews.closeAll();
      expect(closeCount, 1);
    });
  });
}
