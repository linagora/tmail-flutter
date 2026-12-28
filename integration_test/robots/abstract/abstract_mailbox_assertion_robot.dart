import 'package:patrol/patrol.dart';

abstract class AbstractMailboxAssertionRobot {
  Future<void> expectMailboxVisible(PatrolFinder finder);
  Future<void> expectSubfolderNotExist(PatrolFinder finder);
  Future<void> expectPersonalInboxSelected();
  Future<void> expectTeamMailboxCollapsed(String teamMailboxEmail);
  Future<void> expectTeamMailboxChildVisible(
    String teamMailboxEmail,
    String childName,
  );
  Future<void> expectMailboxSelected(PatrolFinder mailbox);
  Future<void> expectMailboxUnreadCount(PatrolFinder mailbox, int count);
  Future<void> expectLabelSelected(PatrolFinder label);
  Future<void> expectContextMenuActions({
    Set<String> shown = const {},
    Set<String> hidden = const {},
  });
  Future<void> expectTextShown(String text);
  Future<void> expectSubaddressingAllowed(String folderName);
  Future<void> expectClipboardText(String text);
  Future<void> expectLabelActionsOffered(PatrolFinder label);
  Future<void> expectLabelActionsNotOffered(PatrolFinder label);
}
