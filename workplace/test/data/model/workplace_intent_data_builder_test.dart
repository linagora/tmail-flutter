import 'package:flutter_test/flutter_test.dart';
import 'package:workplace/data/model/workplace_enums.dart';
import 'package:workplace/data/model/workplace_intent_data_builder.dart';
import 'package:workplace/domain/entity/workplace_intent_config.dart';
import 'package:workplace/domain/entity/workplace_theme.dart';

void main() {
  test('MOVE sends its files and only the Drive tab', () {
    const config = WorkplaceMoveIntentConfig(fileIds: ['one', 'two']);

    expect(WorkplaceIntentDataBuilder.actionOf(config), WorkplaceAction.move);
    expect(WorkplaceIntentDataBuilder.dataOf(config), {
      'fileIds': ['one', 'two'],
      'tabs': ['drive'],
    });
  });

  test('MOVE includes a supplied starting folder, label, and theme', () {
    const config = WorkplaceMoveIntentConfig(
      fileIds: ['one'],
      defaultDirId: 'folder',
      confirmLabel: 'Move here',
      theme: WorkplaceTheme.dark,
    );

    expect(WorkplaceIntentDataBuilder.dataOf(config), {
      'fileIds': ['one'],
      'tabs': ['drive'],
      'defaultDirId': 'folder',
      'confirmLabel': 'Move here',
      'theme': {'type': 'dark'},
    });
  });
}
