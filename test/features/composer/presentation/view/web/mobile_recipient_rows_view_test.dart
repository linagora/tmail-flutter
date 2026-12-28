import 'package:core/presentation/resources/image_paths.dart';
import 'package:core/presentation/utils/responsive_utils.dart';
import 'package:core/presentation/utils/theme_utils.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:tmail_ui_user/features/composer/presentation/controller/rich_text_web_controller.dart';
import 'package:tmail_ui_user/features/composer/presentation/styles/composer_style.dart';
import 'package:tmail_ui_user/features/composer/presentation/styles/mobile_app_bar_composer_widget_style.dart';
import 'package:tmail_ui_user/features/composer/presentation/view/web/mobile_recipient_rows_view.dart';
import 'package:tmail_ui_user/features/composer/presentation/widgets/mobile/from_composer_mobile_widget.dart';
import 'package:tmail_ui_user/features/composer/presentation/widgets/recipient_composer_widget.dart';
import 'package:tmail_ui_user/features/composer/presentation/widgets/subject_composer_widget.dart';
import 'package:tmail_ui_user/features/composer/presentation/widgets/web/attachment_composer_widget.dart';
import 'package:tmail_ui_user/features/composer/presentation/widgets/web/toolbar_rich_text_widget.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations_delegate.dart';
import 'package:tmail_ui_user/main/localizations/localization_service.dart';

import 'mobile_recipient_rows_fixtures.dart';

const _editor = Key('editor');
const _normal = (attachments: _Attachments.none, isToolbarOpen: false);
const _collapsed = (attachments: _Attachments.collapsed, isToolbarOpen: false);
const _toolbar = (attachments: _Attachments.none, isToolbarOpen: true);
const _both = (attachments: _Attachments.expanded, isToolbarOpen: true);
enum _Attachments { none, expanded, collapsed }
typedef _Controls = ({_Attachments attachments, bool isToolbarOpen});
typedef _Recipients = ({int to, int cc, double offset});

void main() {
  setUpAll(() async {
    // The toolbar wraps by text width, so the limits only hold with the app font.
    final font = FontLoader(ThemeUtils.defaultTextStyleInterFont.fontFamily!)
      ..addFont(rootBundle.load('packages/linagora_design_flutter/assets/fonts/TwakeInter-Medium.ttf'));
    await font.load();
    Get.put(ResponsiveUtils());
    Get.put(ImagePaths());
  });
  tearDownAll(Get.reset);

  testWidgets('Restored scroll offset keeps From visible', (tester) => _checkVisibleRows(tester, 1, offset: 56));

  for (final cc in [0, 1]) {
    testWidgets('All rows fully visible with one To chip and $cc Cc chips',
      (tester) => _checkVisibleRows(tester, cc));
  }

  testWidgets('Collapsed attachments leave all rows visible',
    (tester) => _checkVisibleRows(tester, 1, controls: _collapsed));

  testWidgets('Collapsed attachments with a size warning fit their reserve', (tester) async {
    await _pumpComposer(tester, controls: _collapsed);
    expect(tester.getSize(find.byType(AttachmentComposerWidget)).height,
      lessThanOrEqualTo(ComposerStyle.mobileCollapsedAttachmentsHeight));
  });

  testWidgets('Long lists scroll and leave room for the editor', (tester) async {
    final scroll = await _pumpComposer(tester);
    expect(scroll.position.maxScrollExtent, greaterThan(0));
    expect(tester.getSize(find.byKey(_editor)).height, greaterThanOrEqualTo(100));
    scroll.jumpTo(scroll.position.maxScrollExtent);
    await tester.pump();
    expect(tester.getBottomLeft(find.byType(RecipientComposerWidget).last).dy, closeTo(_subjectTop(tester), 0.01));
  });

  testWidgets('Open toolbar that wraps still leaves room for the editor', (tester) async {
    final scroll = await _pumpComposer(tester, controls: _toolbar);
    expect(tester.getSize(find.byType(ToolbarRichTextWidget)).height, 104);
    expect(tester.getSize(find.byKey(_editor)).height, 100);
    expect(scroll.position.viewportDimension, 372);
    expect(scroll.position.maxScrollExtent, greaterThan(0));
  });

  testWidgets('Wrapped toolbar leaves room for the editor on narrow phones', (tester) async {
    for (final width in [386.0, 385.0, 375.0, 360.0, 327.0, 326.0]) {
      await tester.pumpWidget(const SizedBox.shrink());
      await _pumpComposer(tester, size: Size(width, 681), controls: _toolbar);
      expect(tester.getSize(find.byType(ToolbarRichTextWidget)).height,
        ComposerStyle.getMobileToolbarHeight(width), reason: 'width $width');
      expect(tester.getSize(find.byKey(_editor)).height, greaterThanOrEqualTo(100), reason: 'width $width');
    }
  });

  testWidgets('Attachments and formatting fit with the minimum cap', (tester) async {
    final scroll = await _pumpComposer(tester, controls: _both);
    expect(scroll.position.viewportDimension, closeTo(272.4, 0.01));
    expect(tester.getSize(find.byType(AttachmentComposerWidget)).height, 188);
    expect(tester.getSize(find.byKey(_editor)).height, greaterThan(0));
  });

  testWidgets('Short composer leaves space for the editor', (tester) async {
    final scroll = await _pumpComposer(tester, size: const Size(402, 380));
    expect(scroll.position.viewportDimension, 175);
    expect(tester.getSize(find.byKey(_editor)).height, greaterThanOrEqualTo(100));
  });
}

double _subjectTop(WidgetTester tester) => tester.getTopLeft(find.byType(SubjectComposerWidget)).dy;

Future<void> _checkVisibleRows(WidgetTester tester, int cc, {double offset = 0, _Controls controls = _normal}) async {
  final scroll = await _pumpComposer(tester, chips: (to: 1, cc: cc, offset: offset), controls: controls);
  final rows = find.byType(RecipientComposerWidget);
  expect(rows, findsNWidgets(4));
  var bottom = MobileAppBarComposerWidgetStyle.height;
  for (final row in [find.byType(FromComposerMobileWidget), ...List.generate(4, rows.at)]) {
    final rect = tester.getRect(row);
    expect(rect.top, greaterThanOrEqualTo(bottom), reason: 'Row overlaps the app bar or previous row');
    expect(rect.bottom, lessThanOrEqualTo(_subjectTop(tester)), reason: 'Row extends behind Subject');
    bottom = rect.bottom;
  }
  expect(scroll.position.maxScrollExtent, 0);
  expect(scroll.offset, 0);
  expect(tester.getSize(find.byType(SubjectComposerWidget)).height, 49);
}

Future<ScrollController> _pumpComposer(
  WidgetTester tester, {
  Size size = const Size(402, 681),
  _Recipients chips = (to: 20, cc: 0, offset: 0),
  _Controls controls = _normal,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  final scroll = ScrollController(initialScrollOffset: chips.offset);
  addTearDown(scroll.dispose);
  final subject = TextEditingController();
  addTearDown(subject.dispose);
  await tester.pumpWidget(GetMaterialApp(
    localizationsDelegates: const [
      AppLocalizationsDelegate(),
      ...GlobalMaterialLocalizations.delegates,
    ],
    supportedLocales: LocalizationService.supportedLocales,
    home: Scaffold(
      body: Column(children: [
        const SizedBox(height: MobileAppBarComposerWidgetStyle.height),
        MobileRecipientRowsView(
          controller: scroll,
          layout: (
            maxHeight: size.height,
            maxWidth: size.width,
            attachmentsHeight: ComposerStyle.getMobileAttachmentsHeight(
              hasAttachments: controls.attachments != _Attachments.none,
              isCollapsed: controls.attachments == _Attachments.collapsed,
            ),
            isToolbarOpen: controls.isToolbarOpen,
          ),
          child: recipientRows(to: chips.to, cc: chips.cc),
        ),
        SubjectComposerWidget(
          focusNode: null, textController: subject, onTextChange: null,
          padding: ComposerStyle.mobileSubjectPadding, margin: ComposerStyle.mobileSubjectMargin,
        ),
        const Expanded(child: SizedBox.expand(key: _editor)),
        if (controls.attachments != _Attachments.none)
          attachmentList(isCollapsed: controls.attachments == _Attachments.collapsed),
        if (controls.isToolbarOpen)
          ToolbarRichTextWidget(
            richTextController: RichTextWebController(),
            imagePaths: Get.find(),
            isMobile: true,
            padding: ComposerStyle.richToolbarPadding,
          ),
      ]),
    ),
  ));
  await tester.pump();
  return scroll;
}
