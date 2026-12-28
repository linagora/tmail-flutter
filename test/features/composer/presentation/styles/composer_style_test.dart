import 'package:flutter_test/flutter_test.dart';
import 'package:tmail_ui_user/features/composer/presentation/styles/composer_style.dart';

typedef _Controls = ({bool hasAttachments, bool isToolbarOpen});

const _normal = (hasAttachments: false, isToolbarOpen: false);
const _attachmentsOnly = (hasAttachments: true, isToolbarOpen: false);
const _toolbar = (hasAttachments: false, isToolbarOpen: true);
const _both = (hasAttachments: true, isToolbarOpen: true);

void main() {
  test('Recipient height reserves control space with a 40% minimum', () {
    for (final (height, controls, expected) in <(double, _Controls, double)>[
      (681.0, _normal, 476.0),
      (681.0, _attachmentsOnly, 286.0),
      (681.0, _toolbar, 372.0),
      (681.0, _both, 272.4),
      (380.0, _normal, 175.0),
      (380.0, _attachmentsOnly, 152.0),
      (380.0, _toolbar, 152.0),
      (380.0, _both, 152.0),
    ]) {
      final cap = ComposerStyle.getMaxHeightMobileRecipients(
        height,
        maxWidth: 402,
        hasAttachments: controls.hasAttachments,
        isToolbarOpen: controls.isToolbarOpen,
      );
      expect(cap, closeTo(expected, 0.01));
      expect(cap, greaterThanOrEqualTo(height * 0.4));
    }
  });

  test('Recipient height reserves more for a toolbar wrapped on a narrow composer', () {
    for (final (width, expected) in [(386.0, 372.0), (375.0, 324.0), (320.0, 276.0)]) {
      final cap = ComposerStyle.getMaxHeightMobileRecipients(
        681,
        maxWidth: width,
        hasAttachments: false,
        isToolbarOpen: true,
      );
      expect(cap, expected);
    }
  });
}
