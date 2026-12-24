import '../../base/base_test_scenario.dart';
import '../../robots/mobile/mobile_composer_drive_card_robot.dart';

/// A Drive file attached as a link lands where the caret is, as one whole card
/// the user cannot type into, wherever the caret stands in the text.
class InsertDriveLinkCardAtCaretScenario extends BaseTestScenario {
  const InsertDriveLinkCardAtCaretScenario(super.$, super.robots);

  @override
  Future<void> runTestLogic() async {
    final composerRobot = robots.composerRobot();
    final driveCards = MobileComposerDriveCardRobot($, composerRobot.findComposerController);

    await robots.commonRobot().waitForMailboxReady();
    await robots.threadRobot().openComposer();
    await composerRobot.expectComposerViewVisible();
    await composerRobot.grantContactPermission();
    await composerRobot.addContent('ready');
    await composerRobot.waitForBodyContaining('ready');

    // The one blank line below the cards is where the user goes on typing.
    const pickedByCaret = {
      0: ['[a.pdf]', '', 'hello'],
      2: ['he', '[a.pdf]', '', 'llo'],
      5: ['hello', '[a.pdf]', ''],
    };
    for (final MapEntry(key: offset, value: blocks) in pickedByCaret.entries) {
      await driveCards.setBodyWithCaret('hello', offset);
      await driveCards.pickFromDrive(['a.pdf']);
      await driveCards.expectBody(blocks);
    }

    await driveCards.setBodyWithCaret('hello', 2);
    await driveCards.pickFromDrive(['a.pdf', 'b.pdf']);
    await driveCards.expectBody(['he', '[a.pdf][b.pdf]', '', 'llo']);

    // The caret stays after the cards, so this pick lands beside locked ones.
    await driveCards.pickFromDrive(['c.pdf']);
    await driveCards.expectBody(['he', '[a.pdf][b.pdf]', '[c.pdf]', '', 'llo']);
  }
}
