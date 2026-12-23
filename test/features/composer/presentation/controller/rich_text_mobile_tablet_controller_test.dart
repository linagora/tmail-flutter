import 'package:core/utils/html/editor_script/mobile_file_link_card_scripts.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rich_text_composer/rich_text_composer.dart';
import 'package:tmail_ui_user/features/composer/presentation/controller/rich_text_mobile_tablet_controller.dart';

void main() {
  group('startParagraphForInsertedBlock', () {
    late _RecordingWebViewController webView;
    late RichTextMobileTabletController controller;

    setUp(() {
      webView = _RecordingWebViewController();
      controller = RichTextMobileTabletController()
        ..htmlEditorApi = _FakeHtmlEditorApi(webView);
    });

    tearDown(() => debugDefaultTargetPlatformOverride = null);

    test('moves the caret to its own paragraph on iOS', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;

      await controller.startParagraphForInsertedBlock();

      expect(webView.sources, [MobileFileLinkCardScripts.startParagraphAtCaret]);
    });

    test('leaves the editor alone on Android', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;

      await controller.startParagraphForInsertedBlock();

      expect(webView.sources, isEmpty);
    });

    test('completes when the script fails, so the insert still runs', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      webView.error = StateError('web view gone');

      await expectLater(controller.startParagraphForInsertedBlock(), completes);
    });

    test('completes without an editor', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      controller.htmlEditorApi = null;

      await expectLater(controller.startParagraphForInsertedBlock(), completes);
    });
  });
}

class _FakeHtmlEditorApi extends Fake implements HtmlEditorApi {
  _FakeHtmlEditorApi(this.webViewController);

  @override
  final InAppWebViewController webViewController;
}

class _RecordingWebViewController extends Fake implements InAppWebViewController {
  final sources = <String>[];
  Object? error;

  @override
  Future<dynamic> evaluateJavascript({
    required String source,
    ContentWorld? contentWorld,
  }) async {
    sources.add(source);
    if (error case final error?) throw error;
  }
}
