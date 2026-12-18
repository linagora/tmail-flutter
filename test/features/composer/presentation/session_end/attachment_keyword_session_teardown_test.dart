import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';
import 'package:tmail_ui_user/features/composer/presentation/manager/attachment_keyword_config_manager.dart';
import 'package:tmail_ui_user/features/composer/presentation/model/attachment_keyword_config.dart';
import 'package:tmail_ui_user/features/composer/presentation/session_end/attachment_keyword_session_teardown.dart';

import '../manager/attachment_keyword_config_manager_test.mocks.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the next account loads the attachment keywords again', () async {
    final manager = AttachmentKeywordConfigManager()..clearCache();
    final loader = MockAppConfigLoader();
    when(loader.load<AttachmentKeywordConfig>(any, any))
        .thenAnswer((_) async => AttachmentKeywordConfig(includeList: ['invoice']));
    manager.injectLoader(loader);
    await manager.getConfig();

    await const AttachmentKeywordSessionTeardown().onTeardown();
    manager.injectLoader(loader);
    await manager.getConfig();

    verify(loader.load<AttachmentKeywordConfig>(any, any)).called(2);
  });
}
