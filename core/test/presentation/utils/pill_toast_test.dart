import 'dart:convert';

import 'package:core/presentation/utils/pill_toast.dart';
import 'package:core/presentation/utils/responsive_utils.dart';
import 'package:core/presentation/views/toast/tmail_toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mockito/mockito.dart';

class _Responsive extends Mock implements ResponsiveUtils {
  @override
  double getMaxWidthToast(BuildContext context) => 400;
}

class _SvgBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async => ByteData.sublistView(
        Uint8List.fromList(utf8.encode('<svg xmlns="http://www.w3.org/2000/svg" width="1" height="1"/>')),
      );
}

void main() {
  setUp(() => Get.put<ResponsiveUtils>(_Responsive()));

  tearDown(() async {
    await ToastView.dismiss();
    Get.reset();
  });

  Future<BuildContext> pumpHost(WidgetTester tester) async {
    late BuildContext hostContext;
    await tester.pumpWidget(DefaultAssetBundle(
      bundle: _SvgBundle(),
      child: MaterialApp(
        home: Scaffold(body: Builder(builder: (context) {
          hostContext = context;
          return const SizedBox.shrink();
        })),
      ),
    ));
    return hostContext;
  }

  PillToastContent content(VoidCallback onClick) => PillToastContent(
        message: 'Saved',
        pillLabel: 'Organize',
        onPillClick: onClick,
        backgroundColor: Colors.green,
        leadingSvgIcon: 'icon.svg',
      );

  testWidgets('shows the message with the pill, and the pill dismisses then runs its callback', (tester) async {
    final context = await pumpHost(tester);
    var clicked = 0;
    showPillToast(context, content(() => clicked++));
    await tester.pump();

    expect(find.text('Saved'), findsOneWidget);
    await tester.tap(find.widgetWithText(OutlinedButton, 'Organize'));
    await tester.pump();

    expect(clicked, 1);
    expect(find.text('Saved'), findsNothing);
    await tester.pump(const Duration(seconds: 9)); // the toast's own timer
  });

  testWidgets('leaves by itself after its duration without running the callback', (tester) async {
    final context = await pumpHost(tester);
    var clicked = 0;
    showPillToast(context, content(() => clicked++));
    await tester.pump();

    await tester.pump(const Duration(seconds: 9));
    await tester.pump();

    expect(find.text('Saved'), findsNothing);
    expect(clicked, 0);
  });

  testWidgets('an older toast timer leaves the newer toast on screen', (tester) async {
    final context = await pumpHost(tester);
    showPillToast(context, content(() {}));
    await tester.pump();
    await tester.pump(const Duration(seconds: 4));

    showPillToast(
      context,
      PillToastContent(
        message: 'Second',
        pillLabel: 'Organize',
        onPillClick: () {},
        backgroundColor: Colors.green,
        leadingSvgIcon: 'icon.svg',
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 5)); // the first toast's timer ends here

    expect(find.text('Second'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    await tester.pump();
    expect(find.text('Second'), findsNothing);
  });

  testWidgets('an older toast timer leaves a newer toast with no timer on screen', (tester) async {
    final context = await pumpHost(tester);
    showPillToast(context, content(() {}));
    await tester.pump();
    await tester.pump(const Duration(seconds: 4));

    TMailToast.showToast('Offline', context);
    await tester.pump();
    await tester.pump(const Duration(seconds: 5)); // the first toast's timer ends here
    await tester.pump();

    expect(find.text('Offline'), findsOneWidget);
  });
}
