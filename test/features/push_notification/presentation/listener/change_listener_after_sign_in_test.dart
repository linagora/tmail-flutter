import 'package:fcm/model/type_name.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/core/session/session.dart';
import 'package:jmap_dart_client/jmap/core/state.dart' as jmap;
import 'package:tmail_ui_user/features/email/presentation/action/email_ui_action.dart';
import 'package:tmail_ui_user/features/labels/presentation/label_controller.dart';
import 'package:tmail_ui_user/features/mailbox/presentation/action/mailbox_ui_action.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/controller/mailbox_dashboard_controller.dart';
import 'package:tmail_ui_user/features/push_notification/presentation/action/push_notification_state_change_action.dart';
import 'package:tmail_ui_user/features/push_notification/presentation/listener/email_change_listener.dart';
import 'package:tmail_ui_user/features/push_notification/presentation/listener/label_change_listener.dart';
import 'package:tmail_ui_user/features/push_notification/presentation/listener/mailbox_change_listener.dart';
import 'package:tmail_ui_user/features/push_notification/presentation/websocket/web_socket_message.dart';
import 'package:tmail_ui_user/features/push_notification/presentation/websocket/web_socket_queue_handler.dart';

import '../../../../fixtures/session_fixtures.dart';

/// Records what a signed-in dashboard receives from the push listeners.
class _Dashboard extends Fake implements MailboxDashBoardController {
  final emailStates = <jmap.State>[];
  final mailboxStates = <jmap.State>[];

  @override
  final onStart = InternalFinalCallback<void>(callback: () {});

  @override
  final onDelete = InternalFinalCallback<void>(callback: () {});

  @override
  void dispatchEmailUIAction(EmailUIAction newAction) {
    emailStates.add((newAction as RefreshChangeEmailAction).newState);
  }

  @override
  void dispatchMailboxUIAction(MailboxUIAction newAction) {
    mailboxStates.add((newAction as RefreshChangeMailboxAction).newState);
  }
}

class _Queue extends Fake implements WebSocketQueueHandler {
  final states = <jmap.State>[];

  @override
  void enqueue(WebSocketMessage message) => states.add(message.newState);
}

class _Labels extends Fake implements LabelController {
  final queue = _Queue();

  @override
  final onStart = InternalFinalCallback<void>(callback: () {});

  @override
  final onDelete = InternalFinalCallback<void>(callback: () {});

  @override
  AccountId? get accountId => AccountId(Id('account'));

  @override
  Session? get session => SessionFixtures.aliceSession;

  @override
  jmap.State? get currentLabelState => jmap.State('shown');

  @override
  final isLabelSettingEnabled = RxBool(true);

  @override
  WebSocketQueueHandler? get webSocketQueueHandler => queue;
}

/// The controllers one sign in registers.
class _SignedIn {
  final dashboard = _Dashboard();
  final labels = _Labels();

  _SignedIn() {
    Get.put<MailboxDashBoardController>(dashboard);
    Get.put<LabelController>(labels);
  }
}

void _signOut() {
  Get.delete<MailboxDashBoardController>();
  Get.delete<LabelController>();
}

typedef _Push = void Function(jmap.State state);
typedef _Received = List<jmap.State> Function(_SignedIn session);

void main() {
  final accountId = AccountId(Id('account'));
  final first = jmap.State('first');
  final second = jmap.State('second');

  setUp(() => debugDefaultTargetPlatformOverride = TargetPlatform.linux);

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    Get.reset();
  });

  void pushEmail(jmap.State state) => EmailChangeListener.instance.dispatchActions([
        SynchronizeEmailOnForegroundAction(
          TypeName.emailType,
          state,
          accountId,
          SessionFixtures.aliceSession,
          storeOfflineBodies: false,
          updateDeliveryAndNotifications: false,
        ),
      ]);

  void pushMailbox(jmap.State state) => MailboxChangeListener.instance.dispatchActions([
        SynchronizeMailboxOnForegroundAction(TypeName.mailboxType, state, accountId),
      ]);

  void pushLabel(jmap.State state) => LabelChangeListener.instance.dispatchActions([
        SynchronizeLabelOnForegroundAction(TypeName.labelType, state, accountId),
      ]);

  final channels = <String, ({_Push push, _Received received})>{
    'email': (push: pushEmail, received: (session) => session.dashboard.emailStates),
    'mailbox': (push: pushMailbox, received: (session) => session.dashboard.mailboxStates),
    'label': (push: pushLabel, received: (session) => session.labels.queue.states),
  };

  for (final MapEntry(key: name, value: channel) in channels.entries) {
    test('$name changes reach the controller of the latest sign in', () {
      final before = _SignedIn();
      channel.push(first);
      _signOut();
      final after = _SignedIn();
      channel.push(second);

      expect(channel.received(before), [first]);
      expect(channel.received(after), [second]);
    });

    test('a $name push while signed out reaches nobody and the next sign in still gets pushes', () {
      final before = _SignedIn();
      _signOut();

      expect(() => channel.push(first), returnsNormally);
      final after = _SignedIn();
      channel.push(second);

      expect(channel.received(before), isEmpty);
      expect(channel.received(after), [second]);
    });
  }
}
