import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/jmap/mail/email/keyword_identifier.dart';
import 'package:model/email/presentation_email.dart';
import 'package:tmail_ui_user/features/labels/domain/model/restricted_distribution.dart';
import 'package:tmail_ui_user/features/labels/presentation/extensions/restricted_distribution_reader.dart';
import 'package:tmail_ui_user/features/labels/presentation/providers/restricted_distribution_providers.dart';

void main() {
  final drEmail = PresentationEmail(keywords: {KeyWordIdentifier('dr'): true});

  Future<BuildContext> pumpContext(WidgetTester tester, RestrictedDistributionStatus status) async {
    late BuildContext captured;
    await tester.pumpWidget(ProviderScope(
      overrides: [restrictedDistributionStatusProvider.overrideWithValue(status)],
      child: Builder(builder: (context) {
        captured = context;
        return const SizedBox.shrink();
      }),
    ));
    return captured;
  }

  group('readIsRestrictedEmail', () {
    test('should fail closed for an email with dr without a context', () {
      expect(readIsRestrictedEmail(null, drEmail), isTrue);
    });

    test('should not restrict an email without dr without a context', () {
      expect(readIsRestrictedEmail(null, PresentationEmail()), isFalse);
    });

    testWidgets('should restrict an email with dr when the account has the dr label', (tester) async {
      final context = await pumpContext(tester, RestrictedDistributionStatus.on);

      expect(readIsRestrictedEmail(context, drEmail), isTrue);
    });

    testWidgets('should not restrict an email with dr when the account has no dr label', (tester) async {
      final context = await pumpContext(tester, RestrictedDistributionStatus.off);

      expect(readIsRestrictedEmail(context, drEmail), isFalse);
    });
  });
}
