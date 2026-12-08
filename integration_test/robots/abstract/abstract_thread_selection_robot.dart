abstract class AbstractThreadSelectionRobot {
  Future<void> selectEmailWithSubject(String subject);
  Future<void> selectEmailsWithSubjects(List<String> subjects);
  Future<void> tapStarSelectedEmails();
  Future<void> tapUnstarSelectedEmails();
}
