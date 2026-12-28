import 'package:core/presentation/resources/image_paths.dart';
import 'package:core/presentation/utils/responsive_utils.dart';
import 'package:core/presentation/utils/theme_utils.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:jmap_dart_client/jmap/mail/email/email_address.dart';
import 'package:model/email/prefix_email_address.dart';
import 'package:tmail_ui_user/features/composer/presentation/controller/rich_text_web_controller.dart';
import 'package:tmail_ui_user/features/composer/presentation/model/prefix_recipient_state.dart';
import 'package:tmail_ui_user/features/composer/presentation/styles/composer_style.dart';
import 'package:tmail_ui_user/features/composer/presentation/styles/mobile_app_bar_composer_widget_style.dart';
import 'package:tmail_ui_user/features/composer/presentation/view/web/mobile_recipient_rows_view.dart';
import 'package:tmail_ui_user/features/composer/presentation/widgets/mobile/from_composer_mobile_widget.dart';
import 'package:tmail_ui_user/features/composer/presentation/widgets/recipient_composer_widget.dart';
import 'package:tmail_ui_user/features/composer/presentation/widgets/subject_composer_widget.dart';
import 'package:tmail_ui_user/features/composer/presentation/widgets/web/attachment_composer_widget.dart';
import 'package:tmail_ui_user/features/composer/presentation/widgets/web/toolbar_rich_text_widget.dart';
import 'package:tmail_ui_user/features/upload/domain/model/upload_task_id.dart';
import 'package:tmail_ui_user/features/upload/presentation/model/upload_file_state.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations_delegate.dart';
import 'package:tmail_ui_user/main/localizations/localization_service.dart';

const _editor = Key('editor');
const _normal = (hasAttachments: false, isToolbarOpen: false);
const _toolbar = (hasAttachments: false, isToolbarOpen: true);
const _both = (hasAttachments: true, isToolbarOpen: true);
typedef _Controls = ({bool hasAttachments, bool isToolbarOpen});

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

Future<void> _checkVisibleRows(WidgetTester tester, int cc, {double offset = 0}) async {
  final scroll = await _pumpComposer(tester, chips: (to: 1, cc: cc, offset: offset));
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
            hasAttachments: controls.hasAttachments,
            isToolbarOpen: controls.isToolbarOpen,
          ),
          child: _rows(chips),
        ),
        SubjectComposerWidget(
          focusNode: null, textController: subject, onTextChange: null,
          padding: ComposerStyle.mobileSubjectPadding, margin: ComposerStyle.mobileSubjectMargin,
        ),
        const Expanded(child: SizedBox.expand(key: _editor)),
        if (controls.hasAttachments) _attachments(),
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

typedef _Recipients = ({int to, int cc, double offset});
Widget _rows(_Recipients chips) => Column(children: [
  FromComposerMobileWidget(
    imagePaths: Get.find(), responsiveUtils: Get.find(),
    margin: ComposerStyle.mobileRecipientMargin, padding: ComposerStyle.mobileRecipientPadding,
  ),
  _recipient(PrefixEmailAddress.to, chips.to),
  _recipient(PrefixEmailAddress.cc, chips.cc),
  _recipient(PrefixEmailAddress.bcc, 0),
  _recipient(PrefixEmailAddress.replyTo, 0),
]);

Widget _recipient(PrefixEmailAddress prefix, int count) => RecipientComposerWidget(
  prefix: prefix,
  isTestingForWeb: true,
  fromState: PrefixRecipientState.enabled,
  toState: PrefixRecipientState.enabled,
  ccState: PrefixRecipientState.enabled,
  bccState: PrefixRecipientState.enabled,
  replyToState: PrefixRecipientState.enabled,
  listEmailAddress: List.generate(count, (i) => EmailAddress(null, 'recipient$i@example.com')),
  imagePaths: Get.find(),
  maxWidth: 402,
  margin: ComposerStyle.mobileRecipientMargin,
  padding: ComposerStyle.mobileRecipientPadding,
);

Widget _attachments() => AttachmentComposerWidget(
  listFileUploaded: List.generate(10, (i) => UploadFileState(UploadTaskId('$i'))),
  isCollapsed: false, onDeleteAttachmentAction: (_) {}, onToggleExpandAttachmentAction: (_) {},
  onPreviewAttachmentAction: (_) {},
);
