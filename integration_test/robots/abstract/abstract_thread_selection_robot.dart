abstract class AbstractThreadSelectionRobot {
  Future<void> selectEmailWithSubject(String subject);
  Future<void> tapStarSelectedEmails();
  Future<void> tapUnstarSelectedEmails();
}
