import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show Element;
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:patrol/patrol.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/controller/mailbox_dashboard_controller.dart';
import 'package:tmail_ui_user/features/thread/presentation/thread_controller.dart';
import 'package:tmail_ui_user/features/thread/presentation/widgets/email_tile_web_builder.dart';

// Shows whether a checkbox tap reached selectEmail and whether a list reload undid it.
class WebSelectionTrace {
  WebSelectionTrace(this._$, this._subject);

  final PatrolIntegrationTester _$;
  final String _subject;
  final _clock = Stopwatch();
  final _subscriptions = <StreamSubscription<dynamic>>[];

  void start() {
    _guard('start', () {
      _clock.start();
      final dashboard = Get.find<MailboxDashBoardController>();
      final thread = Get.find<ThreadController>();
      _subscriptions
        ..add(dashboard.emailsInCurrentMailbox.stream.listen((_) => logController('list')))
        ..add(thread.viewState.stream.listen((state) => _logState('thread', state)))
        ..add(dashboard.viewState.stream.listen((state) => _logState('dashboard', state)));
    });
  }

  void stop() {
    for (final subscription in _subscriptions) {
      subscription.cancel();
    }
    _subscriptions.clear();
  }

  void logHitTest(Finder target) {
    _guard('hit', () {
      final center = _$.tester.getCenter(target);
      final targetBox = target.evaluate().single.renderObject;
      final path = _$.tester.hitTestOnBinding(center).path.toList();
      _print('hit center=$center hitsTarget=${path.any((entry) => entry.target == targetBox)} '
          'top=${path.take(4).map((entry) => entry.target.runtimeType).join('>')}');
    });
  }

  void logController(String phase, {Finder? tile}) {
    _guard(phase, () {
      final tileElements = tile?.evaluate().toList() ?? const <Element>[];
      final tileEmailId =
          tileElements.isEmpty ? null : (tileElements.first.widget as EmailTileBuilder).presentationEmail.id;
      final dashboard = Get.find<MailboxDashBoardController>();
      final emails = dashboard.emailsInCurrentMailbox;
      final entry = emails.firstWhereOrNull((email) => email.subject == _subject);
      _print('$phase count=${emails.length} entryId=${entry?.id?.id.value} '
          '${tileEmailId == null ? '' : 'tileIdMatches=${entry?.id == tileEmailId} '}'
          'entryMode=${entry?.selectMode} dashboardMode=${dashboard.currentSelectMode.value} '
          'rangeMode=${Get.find<ThreadController>().rangeSelectionMode}');
    });
  }

  void _logState(String source, Either<dynamic, dynamic> state) => _guard(
      source,
      () => _print('$source-state ${state.fold((l) => l.runtimeType, (r) => r.runtimeType)}'));

  void _print(String message) => debugPrintSynchronously(
      '[SELECT trace +${_clock.elapsedMilliseconds}ms] subject="$_subject" $message');

  void _guard(String phase, void Function() body) {
    try {
      body();
    } catch (error) {
      debugPrintSynchronously('[SELECT trace] $phase log failed: $error');
    }
  }
}
