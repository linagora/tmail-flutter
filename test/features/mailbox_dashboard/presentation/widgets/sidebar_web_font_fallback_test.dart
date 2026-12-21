import 'package:core/presentation/constants/constants_ui.dart';
import 'package:core/presentation/resources/image_paths.dart';
import 'package:core/presentation/utils/theme_utils.dart';
import 'package:core/utils/platform_info.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linagora_design_flutter/linagora_design_flutter.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/presentation/widgets/compose_button_widget.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations_delegate.dart';
import 'package:tmail_ui_user/main/localizations/localization_service.dart';

void main() {
  // Set before anything reads ConstantsUI, whose fallback list is resolved once.
  PlatformInfo.isTestingForWeb = true;
  tearDownAll(() => PlatformInfo.isTestingForWeb = false);

  testWidgets(
      'compose button and sidebar labels keep the web font fallback',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => Theme(
        data: ThemeUtils.buildAppTheme(context),
        child: child!,
      ),
      localizationsDelegates: const [
        AppLocalizationsDelegate(),
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: LocalizationService.supportedLocales,
      home: Scaffold(
        body: Column(
          children: [
            ComposeButtonWidget(imagePaths: ImagePaths(), onTapAction: () {}),
            const LinagoraSidebarSectionHeader(label: 'フォルダ'),
            const LinagoraSidebarItem(label: 'صندوق الوارد'),
          ],
        ),
      ),
    ));
    await tester.pump();

    expect(ConstantsUI.fontFamilyFallback, ConstantsUI.webFontFamilyFallback);
    for (final label in ['Compose', 'フォルダ', 'صندوق الوارد']) {
      final paragraph = tester.widget<RichText>(find.byWidgetPredicate(
        (widget) => widget is RichText && widget.text.toPlainText() == label,
      ));
      expect(
        paragraph.text.style?.fontFamilyFallback,
        ConstantsUI.webFontFamilyFallback,
        reason: label,
      );
    }
  });
}
