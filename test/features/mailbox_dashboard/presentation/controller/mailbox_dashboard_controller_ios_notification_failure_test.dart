import 'dart:async';

import 'package:core/presentation/state/failure.dart';
import 'package:core/presentation/state/success.dart';
import 'package:dartz/dartz.dart' show Either, Left, Right;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/mail/email/email.dart';
import 'package:mockito/mockito.dart';
import 'package:model/email/presentation_email.dart';
import 'package:model/notification/notification_payload.dart';
import 'package:rxdart/subjects.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/action/download_ui_action.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/controller/mailbox_dashboard_controller.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/model/dashboard_routes.dart';
import 'package:tmail_ui_user/features/thread/domain/state/get_email_by_id_state.dart';
import 'package:tmail_ui_user/main/exceptions/remote/network_exception.dart';
import 'package:tmail_ui_user/main/utils/ios_notification_manager.dart';

import '../../../../fixtures/delegation_fixtures.dart';
import 'mailbox_dashboard_controller_test_harness.dart';

void main() {
  setUpMailboxDashboardControllerTest();

  late IOSNotificationManager iosNotificationManager;
  late StreamController<Either<Failure, Success>> fetch;
  final ios = TargetPlatformVariant.only(TargetPlatform.iOS);

  setUp(() {
    iosNotificationManager = IOSNotificationManager();
    Get.put<IOSNotificationManager>(iosNotificationManager);
    when(emailReceiveManager.pendingSharedFileInfo).thenAnswer((_) => BehaviorSubject.seeded([]));
    when(downloadController.downloadUIAction).thenAnswer((_) => Rxn(DownloadUIAction.idle));
    when(labelController.isLabelSettingEnabled).thenReturn(RxBool(false));
    fetch = StreamController();
    reset(getEmailByIdInteractor);
    when(getEmailByIdInteractor.execute(any, any, any, properties: anyNamed('properties')))
        .thenAnswer((_) => fetch.stream);
  });

  tearDown(() async {
    Get.delete<IOSNotificationManager>();
    reset(getEmailByIdInteractor);
    await fetch.close();
  });

  /// The app is back from the background on the email list, then the user taps a notification.
  Future<void> tapNotificationFromBackground(WidgetTester tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await pumpLocalizedApp(tester, container: container);
    Get.delete<MailboxDashBoardController>(force: true);
    Get.put(mailboxDashboardController);
    mailboxDashboardController.onReady();
    mailboxDashboardController.handleReloaded(DelegationFixtures.session());
    await tester.pump();
    expect(mailboxDashboardController.dashboardRoute.value, DashboardRoutes.thread);

    iosNotificationManager.setPendingCurrentEmailId(NotificationPayload(emailId: EmailId(Id('e-1'))));
    await tester.pump();
    expect(mailboxDashboardController.dashboardRoute.value, DashboardRoutes.waiting);
  }

  testWidgets('goes back to the email list when Email/get fails on a socket error', (tester) async {
    await tapNotificationFromBackground(tester);

    fetch.add(Left(GetEmailByIdFailure(const SocketError())));
    await tester.pump();

    expect(mailboxDashboardController.dashboardRoute.value, DashboardRoutes.thread);
  }, variant: ios);

  testWidgets('goes back to the email list when Email/get fails on a connection error', (tester) async {
    await tapNotificationFromBackground(tester);

    fetch.add(Left(GetEmailByIdFailure(const ConnectionError())));
    await tester.pump();

    expect(mailboxDashboardController.dashboardRoute.value, DashboardRoutes.thread);
  }, variant: ios);

  testWidgets('keeps a newer notification email open when an older Email/get fails late', (tester) async {
    await tapNotificationFromBackground(tester);
    final newerFetch = StreamController<Either<Failure, Success>>();
    addTearDown(newerFetch.close);
    when(getEmailByIdInteractor.execute(any, any, any, properties: anyNamed('properties')))
        .thenAnswer((_) => newerFetch.stream);
    iosNotificationManager.setPendingCurrentEmailId(NotificationPayload(emailId: EmailId(Id('e-2'))));
    await tester.pump();
    newerFetch.add(Right(GetEmailByIdSuccess(PresentationEmail(id: EmailId(Id('e-2'))))));
    await tester.pump();
    expect(mailboxDashboardController.dashboardRoute.value, DashboardRoutes.threadDetailed);

    fetch.add(Left(GetEmailByIdFailure(const ConnectionError())));
    await tester.pump();

    expect(mailboxDashboardController.dashboardRoute.value, DashboardRoutes.threadDetailed);
  }, variant: ios);
}
