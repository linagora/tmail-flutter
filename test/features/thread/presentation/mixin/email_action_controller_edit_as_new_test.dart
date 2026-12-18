import 'dart:async';

import 'package:core/presentation/resources/image_paths.dart';
import 'package:core/presentation/utils/responsive_utils.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/mail/email/email.dart';
import 'package:jmap_dart_client/jmap/mail/email/keyword_identifier.dart';
import 'package:model/email/presentation_email.dart';
import 'package:tmail_ui_user/features/labels/domain/model/restricted_distribution.dart';
import 'package:tmail_ui_user/features/labels/presentation/providers/restricted_distribution_providers.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/controller/mailbox_dashboard_controller.dart';
import 'package:tmail_ui_user/features/thread/presentation/mixin/email_action_controller.dart';

import '../../../../fixtures/widget_fixtures.dart';

class _DashboardUsed implements Exception {
  const _DashboardUsed();
}

// Any use of the dashboard past construction means the composer is being opened.
class _FakeDashboardController extends Fake implements MailboxDashBoardController {
  bool touched = false;

  @override
  InternalFinalCallback<void> get onStart => InternalFinalCallback<void>(callback: () {});

  @override
  InternalFinalCallback<void> get onDelete => InternalFinalCallback<void>(callback: () {});

  @override
  dynamic noSuchMethod(Invocation invocation) {
    touched = true;
    throw const _DashboardUsed();
  }
}

class _EmailHost with EmailActionController {
  @override
  bool get isAuthenticatedWithOidc => false;
  @override
  AccountId? get activeAccountId => null;
}

void main() {
  final drEmail = PresentationEmail(keywords: {KeyWordIdentifier('dr'): true});
  final plainEmail = PresentationEmail();

  late _FakeDashboardController dashboard;

  setUp(() {
    dashboard = Get.put<MailboxDashBoardController>(_FakeDashboardController()) as _FakeDashboardController;
    Get.put(ResponsiveUtils());
    Get.put(ImagePaths());
  });

  tearDown(Get.reset);

  Future<bool> opensComposer(
    WidgetTester tester,
    RestrictedDistributionStatus status,
    PresentationEmail email, {
    EmailId? savedEmailTemplateId,
  }) async {
    await tester.pumpWidget(WidgetFixtures.makeTestableWidget(
      providerContainer: ProviderContainer.test(overrides: [
        restrictedDistributionStatusProvider.overrideWithValue(status),
      ]),
      child: const SizedBox.shrink(),
    ));
    await tester.pumpAndSettle();
    // Only the fake's own signal is swallowed: any other error still fails the test.
    runZonedGuarded(() => _EmailHost().editAsNewEmail(email, savedEmailTemplateId: savedEmailTemplateId), (error, stack) {
      if (error is! _DashboardUsed) Error.throwWithStackTrace(error, stack);
    });
    await tester.pump();
    return dashboard.touched;
  }

  group('editAsNewEmail', () {
    testWidgets('should not open the composer for an email with dr when the account has the dr label', (tester) async {
      expect(await opensComposer(tester, RestrictedDistributionStatus.on, drEmail), isFalse);
    });

    testWidgets('should not open the composer for an email with dr while the status is unknown', (tester) async {
      expect(await opensComposer(tester, RestrictedDistributionStatus.unknown, drEmail), isFalse);
    });

    testWidgets('should open the composer for an email with dr when the account has no dr label', (tester) async {
      expect(await opensComposer(tester, RestrictedDistributionStatus.off, drEmail), isTrue);
    });

    testWidgets('should open the composer for an email without dr', (tester) async {
      expect(await opensComposer(tester, RestrictedDistributionStatus.on, plainEmail), isTrue);
    });

    testWidgets('should open the composer for a template with dr when the account has the dr label', (tester) async {
      expect(
        await opensComposer(tester, RestrictedDistributionStatus.on, drEmail, savedEmailTemplateId: EmailId(Id('template'))),
        isTrue,
      );
    });

    testWidgets('should open the composer for a template with dr while the status is unknown', (tester) async {
      expect(
        await opensComposer(tester, RestrictedDistributionStatus.unknown, drEmail, savedEmailTemplateId: EmailId(Id('template'))),
        isTrue,
      );
    });
  });
}
