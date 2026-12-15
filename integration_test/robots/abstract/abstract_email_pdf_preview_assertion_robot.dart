abstract class AbstractEmailPdfPreviewAssertionRobot {
  Future<void> expectPasswordPrompt({required bool showsIncorrectPassword});
  Future<void> expectPdfOpened();
  Future<void> expectPasswordProtectedMessage();
  /// Checks the opened PDF offers Print or not, on a browser that can print.
  void expectPrintOffered({required bool isOffered});
}
