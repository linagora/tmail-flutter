import 'dart:convert';

import 'package:core/core.dart';
import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/core/unsigned_int.dart';
import 'package:model/email/attachment.dart';
import 'package:tmail_ui_user/features/email/presentation/controller/single_email_controller.dart';
import 'package:tmail_ui_user/features/email/presentation/widgets/attachment_item_widget.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations_delegate.dart';

class _IdleController extends Fake implements SingleEmailController {
  @override
  final onStart = InternalFinalCallback<void>(callback: () {});
  @override
  final onDelete = InternalFinalCallback<void>(callback: () {});
  @override
  final attachmentsViewState = RxMap<Id, Either<Failure, Success>>();
}

class _SvgBundle extends CachingAssetBundle {
  static const _svg = '<svg xmlns="http://www.w3.org/2000/svg" width="1" height="1"/>';

  @override
  Future<ByteData> load(String key) async =>
      ByteData.sublistView(Uint8List.fromList(utf8.encode(_svg)));
}

void main() {
  setUp(() {
    Get.put<ImagePaths>(ImagePaths());
    Get.put<SingleEmailController>(_IdleController());
  });

  tearDown(() {
    Get.reset();
    Intl.defaultLocale = null;
  });

  Future<void> pump(WidgetTester tester, {required Locale locale, UnsignedInt? size}) async {
    await tester.pumpWidget(MaterialApp(
      locale: locale,
      supportedLocales: [locale],
      localizationsDelegates: const [
        AppLocalizationsDelegate(),
        ...GlobalMaterialLocalizations.delegates,
      ],
      home: DefaultAssetBundle(
        bundle: _SvgBundle(),
        child: Scaffold(
          body: AttachmentItemWidget(
            attachment: Attachment(name: 'notes.txt', blobId: Id('blob-1'), size: size),
            imagePaths: Get.find<ImagePaths>(),
            width: 260,
          ),
        ),
      ),
    ));
    // the chip keeps animating, so pumpAndSettle never returns
    await tester.pump();
    await tester.pump();
  }

  group('AttachmentItemWidget size label', () {
    testWidgets('uses French units in a French UI', (tester) async {
      await pump(tester, locale: const Locale('fr', 'FR'), size: UnsignedInt(23));

      expect(find.text('23 o'), findsOneWidget);
    });

    testWidgets('uses English units in an English UI', (tester) async {
      await pump(tester, locale: const Locale('en', 'US'), size: UnsignedInt(23));

      expect(find.text('23 B'), findsOneWidget);
    });

    testWidgets('shows zero for an attachment without a size', (tester) async {
      await pump(tester, locale: const Locale('en', 'US'));

      expect(find.text('0 B'), findsOneWidget);
    });
  });
}
