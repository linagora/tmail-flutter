import 'package:core/utils/html/editor_script/mobile_file_link_card_scripts.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rich_text_composer/rich_text_composer.dart';
import 'package:tmail_ui_user/features/composer/presentation/widgets/mobile/mobile_editor_widget.dart';
import 'package:tmail_ui_user/main/localizations/localization_service.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations_delegate.dart';

import '../../../../base/fake_inappwebview_platform.dart';

void main() {
  testWidgets('keeps file link cards locked once the editor has loaded', (tester) async {
    FakeInAppWebViewPlatform.install();
    final webView = _RecordingWebViewController();
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: const [
        AppLocalizationsDelegate(),
        DefaultMaterialLocalizations.delegate,
        DefaultWidgetsLocalizations.delegate,
      ],
      supportedLocales: LocalizationService.supportedLocales,
      home: Scaffold(
        body: SingleChildScrollView(
          child: MobileEditorWidget(
            content: '',
            direction: TextDirection.ltr,
            onCreatedEditorAction: (_, __, ___) {},
            onLoadCompletedEditorAction: (_, __) {},
          ),
        ),
      ),
    ));
    await tester.pump();

    tester
        .widget<HtmlEditor>(find.byType(HtmlEditor))
        .onCompleted!(_FakeHtmlEditorApi(webView), null);
    await tester.pump();

    expect(
      webView.sources.where((source) => source == MobileFileLinkCardScripts.lockCardsOnEdit),
      hasLength(1),
    );
  });
}

class _FakeHtmlEditorApi extends Fake implements HtmlEditorApi {
  _FakeHtmlEditorApi(this.webViewController);

  @override
  final InAppWebViewController webViewController;
}

class _RecordingWebViewController extends Fake implements InAppWebViewController {
  final sources = <String>[];

  @override
  Future<dynamic> evaluateJavascript({
    required String source,
    ContentWorld? contentWorld,
  }) async => sources.add(source);

  @override
  void addJavaScriptHandler({
    required String handlerName,
    required Function callback,
  }) {}

  @override
  JavaScriptHandlerCallback? removeJavaScriptHandler({required String handlerName}) => null;

  @override
  void dispose({bool isKeepAlive = false}) {}
}
