import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/model/search/quick_search_filter.dart';

/// Pure assertions on filter state and search results.
abstract class AbstractSearchResultAssertionRobot {
  /// Asserts the suggestion-overlay chip reads as selected.
  Future<void> expectQuickSearchFilterSelected(QuickSearchFilter filter);

  /// Asserts no result email carries [subject].
  Future<void> expectEmailSubjectNotPresent(String subject);

  /// Asserts the rendered result shows the unread indicator.
  Future<void> expectEmailWithSubjectMarkedUnread(String subject);

  /// Asserts the rendered result no longer shows the unread indicator.
  Future<void> expectEmailWithSubjectMarkedRead(String subject);

  /// Asserts a rendered Search result now belongs to the Archive mailbox.
  Future<void> expectEmailWithSubjectInArchive(String subject);

  /// Asserts the advanced-search attachment checkbox is checked.
  Future<void> expectAdvancedSearchHasAttachmentChecked();

  /// Asserts the full-screen mobile Search view is gone.
  Future<void> expectSearchViewClosed();
}
