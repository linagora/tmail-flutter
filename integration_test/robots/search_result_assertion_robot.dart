import 'package:core/presentation/views/checkbox/custom_icon_labeled_checkbox.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tmail_ui_user/features/base/model/ui_keys.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/model/search/quick_search_filter.dart';
import 'package:model/extensions/presentation_mailbox_extension.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/widgets/search_filters/search_filter_button.dart';
import 'package:tmail_ui_user/features/search/email/presentation/search_email_view.dart';
import 'package:tmail_ui_user/features/thread/presentation/widgets/email_tile_builder.dart'
    if (dart.library.html) 'package:tmail_ui_user/features/thread/presentation/widgets/email_tile_web_builder.dart';

import '../base/core_robot.dart';
import 'abstract/abstract_search_result_assertion_robot.dart';
import '../utils/wait_for_condition.dart';

/// Widget-property reads; hit-test-independent, so no platform override needed.
class SearchResultAssertionRobot extends CoreRobot
    implements AbstractSearchResultAssertionRobot {
  SearchResultAssertionRobot(super.$);

  @override
  Future<void> expectQuickSearchFilterSelected(QuickSearchFilter filter) async {
    final chip = $(Key('${UiKeys.quickSearchFilterButtonPrefix}${filter.name}'))
        .which<SearchFilterButton>((widget) => widget.isSelected);
    expect(chip.exists, isTrue);
  }

  @override
  Future<void> expectEmailSubjectNotPresent(String subject) async {
    final match = $(EmailTileBuilder).which<EmailTileBuilder>(
      (view) => view.presentationEmail.subject?.contains(subject) == true,
    );
    expect(match.exists, isFalse);
  }

  // Temporary: the listed tiles' read/folder state tells a stale list from a failed action.
  Future<void> _waitOrLogTiles(
    String subject,
    Future<bool> Function() condition,
    String reason,
  ) async {
    try {
      await waitForCondition(condition, reason: reason);
    } catch (_) {
      _logTiles(subject);
      rethrow;
    }
  }

  void _logTiles(String subject) {
    try {
      final tiles = $(EmailTileBuilder).evaluate().map((element) {
        final tile = element.widget as EmailTileBuilder;
        final email = tile.presentationEmail;
        return '${email.subject}:read=${email.hasRead}:selected=${email.isSelected}'
            ':folder=${tile.mailboxContain?.name?.name}';
      }).toList();
      debugPrintSynchronously('[SEARCH STATE] subject="$subject" tiles=$tiles');
    } catch (error) {
      debugPrintSynchronously('[SEARCH STATE] log failed: $error');
    }
  }

  @override
  Future<void> expectEmailWithSubjectMarkedUnread(String subject) async {
    final email = $(EmailTileBuilder).which<EmailTileBuilder>(
      (view) => view.presentationEmail.subject == subject,
    );
    final unreadIcon = email.$(const Key(UiKeys.unreadStatusIcon));

    await _waitOrLogTiles(
      subject,
      () async {
        await $.pump();
        return unreadIcon.evaluate().isNotEmpty;
      },
      'Email "$subject" shows the unread icon',
    );
    expect(unreadIcon.exists, isTrue);
  }

  @override
  Future<void> expectEmailWithSubjectMarkedRead(String subject) async {
    final email = $(EmailTileBuilder).which<EmailTileBuilder>(
      (view) => view.presentationEmail.subject == subject,
    );
    final unreadIcon = email.$(const Key(UiKeys.unreadStatusIcon));

    await _waitOrLogTiles(
      subject,
      () async {
        await $.pump();
        return email.evaluate().isNotEmpty && unreadIcon.evaluate().isEmpty;
      },
      'Email "$subject" is listed without the unread icon',
    );
    expect(email.exists, isTrue);
    expect(unreadIcon.exists, isFalse);
  }

  @override
  Future<void> expectEmailWithSubjectInArchive(String subject) async {
    final archivedEmail = $(EmailTileBuilder).which<EmailTileBuilder>(
      (view) =>
          view.presentationEmail.subject == subject &&
          view.mailboxContain?.isArchive == true,
    );

    await _waitOrLogTiles(
      subject,
      () async {
        await $.pump();
        return archivedEmail.evaluate().isNotEmpty;
      },
      'Email "$subject" is listed in Archive',
    );
    expect(archivedEmail.exists, isTrue);
  }

  @override
  Future<void> expectAdvancedSearchHasAttachmentChecked() async {
    final checkbox =
        $(const ValueKey(UiKeys.advancedSearchHasAttachmentCheckbox))
            .which<CustomIconLabeledCheckbox>((widget) => widget.value);
    expect(checkbox.exists, isTrue);
  }

  @override
  Future<void> expectSearchViewClosed() => waitForCondition(
        () async {
          await $.pump();
          return $(SearchEmailView).evaluate().isEmpty;
        },
        reason: 'The Search view is closed',
      );
}
