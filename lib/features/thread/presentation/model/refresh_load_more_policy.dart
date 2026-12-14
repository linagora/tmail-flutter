import 'package:model/email/presentation_email.dart';

class RefreshLoadMorePolicy {
  RefreshLoadMorePolicy._();

  /// Whether rows may lie past a refresh that filled its limit: a row it shows
  /// that was not listed pushed a listed row out, a changed row of the list it
  /// does not show was cut. Collapsed rows stand for their thread.
  static bool hasRowsPastFullRefresh({
    required Iterable<PresentationEmail> listed,
    required Iterable<PresentationEmail> refreshed,
    required Iterable<PresentationEmail> changedInList,
    required bool collapseThreads,
  }) {
    final listedKeys = _rowKeys(listed, collapseThreads);
    final refreshedKeys = _rowKeys(refreshed, collapseThreads);
    final displacedListedRow =
        refreshedKeys.any((key) => !listedKeys.contains(key)) &&
            listedKeys.any((key) => !refreshedKeys.contains(key));
    return displacedListedRow ||
        _rowKeys(changedInList, collapseThreads)
            .any((key) => !refreshedKeys.contains(key));
  }

  static Set<Object?> _rowKeys(
    Iterable<PresentationEmail> emails,
    bool collapseThreads,
  ) =>
      emails
          .map((email) => collapseThreads ? email.threadId : email.id)
          .toSet();
}
