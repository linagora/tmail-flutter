/// Web only: the more menu a list row shows while the mouse hovers it.
abstract class AbstractThreadHoverMenuRobot {
  Future<void> openMoreActionsMenuOfEmail(String subject);

  Future<void> closeMoreActionsMenu();
}
