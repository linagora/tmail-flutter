import 'abstract_thread_assertion_robot.dart';
import 'abstract_thread_empty_trash_robot.dart';
import 'abstract_thread_hover_menu_robot.dart';
import 'abstract_thread_selection_robot.dart';
import 'abstract_thread_viewport_robot.dart';

abstract class AbstractThreadRobot {
  AbstractThreadAssertionRobot get assertion;
  AbstractThreadEmptyTrashRobot get emptyTrash;
  AbstractThreadSelectionRobot get selection;

  /// Window resizing, null where the platform keeps the device viewport.
  AbstractThreadViewportRobot? get viewport;

  /// Row menus opened by mouse hover, null where rows have no hover actions.
  AbstractThreadHoverMenuRobot? get hoverMenu;

  Future<void> openComposer();
  Future<void> openAppGrid();
  Future<void> openMailbox();
  Future<void> openMailboxUnlessOpen();
  Future<void> openEmailWithSubject(String subject);
  Future<void> tapOnSearchField();
  Future<void> pullToRefreshByEmailSubject(String subject);
  Future<void> deepPullToRefreshByEmailSubject(String subject);
}
