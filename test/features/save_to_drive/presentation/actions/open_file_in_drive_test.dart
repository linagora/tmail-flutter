import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/actions/open_file_in_drive.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/drive_app_root_provider.dart';

void main() {
  testWidgets('a failure after the chip is gone still lets the next tap retry', (tester) async {
    final platformUrl = Uri.parse('https://user.example.com');
    final discovery = Completer<Uri>();
    var builds = 0;
    final container = ProviderContainer.test(overrides: [
      driveAppRootProvider(platformUrl).overrideWith((ref) {
        builds++;
        return builds == 1 ? discovery.future : Future.value(platformUrl);
      }),
    ]);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        home: Consumer(
          builder: (context, ref, _) => TextButton(
            onPressed: () => openFileInDrive(ref, platformUrl, 'file-1'),
            child: const Text('See in Drive'),
          ),
        ),
      ),
    ));

    await tester.tap(find.text('See in Drive'));
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const SizedBox()));
    discovery.completeError(StateError('discovery failed'));
    await tester.pump();

    await expectLater(
      container.read(driveAppRootProvider(platformUrl).future),
      completion(platformUrl),
    );
  });
}
