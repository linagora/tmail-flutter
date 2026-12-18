import 'package:core/presentation/views/html_viewer/html_content_viewer_widget.dart';
import 'package:core/presentation/views/html_viewer/html_viewer_document_builder.dart';
import 'package:core/presentation/views/html_viewer/selection_handle_drag_gesture_recognizer.dart';
import 'package:core/utils/html/html_interaction.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _webViewKey = Key('web_view');
const _webViewSize = Size(300, 400);

// A one-word selection on the second line of the body, in web view pixels.
const _selection = SelectionHandleAreas(
  start: Rect.fromLTRB(100, 40, 100, 60),
  end: Rect.fromLTRB(160, 40, 160, 60),
);

/// Stands in for the iOS web view inside the thread view: like the platform
/// view, it hands every touch to the production recognizers, and the web view
/// wins the touch when one of them wins the arena.
Widget _webView(SelectionHandleHitTest isOnSelectionHandle) {
  final recognizers = HtmlContentViewer.iOSGestureRecognizers(
    isOnSelectionHandle: isOnSelectionHandle,
  ).map((factory) => factory.constructor()).toList();
  addTearDown(() {
    for (final recognizer in recognizers) {
      recognizer.dispose();
    }
  });
  return Listener(
    key: _webViewKey,
    onPointerDown: (event) {
      for (final recognizer in recognizers) {
        recognizer.addPointer(event);
      }
    },
    child: SizedBox.fromSize(size: _webViewSize, child: const ColoredBox(color: Colors.white)),
  );
}

Widget _inVerticalScroll(ScrollController controller, SelectionHandleHitTest hitTest) {
  return Directionality(
    textDirection: TextDirection.ltr,
    child: SingleChildScrollView(
      controller: controller,
      child: Column(children: [
        _webView(hitTest),
        const SizedBox(height: 2000),
      ]),
    ),
  );
}

Offset _webViewPoint(WidgetTester tester, Offset local) =>
    tester.getTopLeft(find.byKey(_webViewKey)) + local;

// Fast enough to pass the drag slop long before the 100 ms long-press.
Future<void> _fastDrag(WidgetTester tester, Offset start, Offset delta) async {
  final gesture = await tester.startGesture(start);
  await gesture.moveBy(delta);
  await gesture.moveBy(delta);
  await gesture.up();
  await tester.pump();
}

class _ReleaseRecordingRecognizer extends SelectionHandleDragGestureRecognizer {
  final releasedPointers = <int>[];

  _ReleaseRecordingRecognizer() : super(isOnSelectionHandle: (_) => true);

  @override
  void didStopTrackingLastPointer(int pointer) => releasedPointers.add(pointer);
}

void main() {
  group('SelectionHandleDragGestureRecognizer in the iOS email body', () {
    late ScrollController scrollController;

    setUp(() => scrollController = ScrollController());
    tearDown(() => scrollController.dispose());

    testWidgets(
      'SHOULD give a fast vertical drag on the end handle to the web view, not the scroll view',
      (tester) async {
        await tester.pumpWidget(_inVerticalScroll(scrollController, _selection.contains));

        await _fastDrag(tester, _webViewPoint(tester, const Offset(160, 70)), const Offset(0, -40));

        expect(scrollController.offset, 0);
      },
    );

    testWidgets(
      'SHOULD give a fast horizontal drag on the start handle to the web view, not the page view',
      (tester) async {
        final pageController = PageController();
        addTearDown(pageController.dispose);
        await tester.pumpWidget(Directionality(
          textDirection: TextDirection.ltr,
          child: PageView(
            controller: pageController,
            children: [
              Align(alignment: Alignment.topLeft, child: _webView(_selection.contains)),
              const SizedBox.shrink(),
            ],
          ),
        ));

        await _fastDrag(tester, _webViewPoint(tester, const Offset(95, 35)), const Offset(-200, 0));
        await tester.pumpAndSettle();

        expect(pageController.page, 0);
      },
    );

    testWidgets(
      'SHOULD NOT take a drag that starts away from the handles, so the email still scrolls',
      (tester) async {
        await tester.pumpWidget(_inVerticalScroll(scrollController, _selection.contains));

        await _fastDrag(tester, _webViewPoint(tester, const Offset(130, 200)), const Offset(0, -40));

        expect(scrollController.offset, greaterThan(0));
      },
    );

    testWidgets(
      'SHOULD NOT take any drag while nothing is selected',
      (tester) async {
        await tester.pumpWidget(_inVerticalScroll(scrollController, (_) => false));

        await _fastDrag(tester, _webViewPoint(tester, const Offset(160, 70)), const Offset(0, -40));

        expect(scrollController.offset, greaterThan(0));
      },
    );

    testWidgets(
      'SHOULD judge the next touch again once a handle drag ends',
      (tester) async {
        var selection = _selection;
        await tester.pumpWidget(_inVerticalScroll(
          scrollController,
          (position) => selection.contains(position),
        ));
        final handlePoint = _webViewPoint(tester, const Offset(160, 70));

        await _fastDrag(tester, handlePoint, const Offset(0, -40));
        selection = const SelectionHandleAreas(
          start: Rect.fromLTRB(10, 300, 10, 320),
          end: Rect.fromLTRB(20, 300, 20, 320),
        );
        await _fastDrag(tester, handlePoint, const Offset(0, -40));

        expect(scrollController.offset, greaterThan(0));
      },
    );
  });

  group('SelectionHandleDragGestureRecognizer pointer tracking', () {
    for (final (name, endEvent) in [
      ('lifts', const PointerUpEvent(pointer: 7)),
      ('is cancelled', const PointerCancelEvent(pointer: 7)),
    ]) {
      testWidgets('SHOULD release the pointer once it $name', (tester) async {
        final recognizer = _ReleaseRecordingRecognizer();
        addTearDown(recognizer.dispose);

        recognizer.addPointer(const PointerDownEvent(pointer: 7));
        GestureBinding.instance.gestureArena.close(7);
        GestureBinding.instance.pointerRouter.route(endEvent);

        expect(recognizer.releasedPointers, [7]);
      });
    }
  });

  group('HtmlContentViewer.iOSGestureRecognizers', () {
    Set<Type> typesOf(Set<Factory<OneSequenceGestureRecognizer>> factories) {
      final recognizers = factories.map((factory) => factory.constructor()).toList();
      addTearDown(() {
        for (final recognizer in recognizers) {
          recognizer.dispose();
        }
      });
      return recognizers.map((recognizer) => recognizer.runtimeType).toSet();
    }

    test('SHOULD name the handle drag in gesture arena logs', () {
      final recognizer = SelectionHandleDragGestureRecognizer(isOnSelectionHandle: (_) => false);
      addTearDown(recognizer.dispose);

      expect(recognizer.debugDescription, 'selection handle drag');
    });

    test('SHOULD keep the long-press and add the handle drag, without horizontal drag by default', () {
      expect(
        typesOf(HtmlContentViewer.iOSGestureRecognizers(isOnSelectionHandle: (_) => false)),
        {LongPressGestureRecognizer, SelectionHandleDragGestureRecognizer},
      );
    });

    test('SHOULD add the horizontal drag when the content scrolls sideways', () {
      expect(
        typesOf(HtmlContentViewer.iOSGestureRecognizers(
          isOnSelectionHandle: (_) => false,
          enableHorizontalScrolling: true,
        )),
        {
          LongPressGestureRecognizer,
          SelectionHandleDragGestureRecognizer,
          HorizontalDragGestureRecognizer,
        },
      );
    });
  });

  group('SelectionHandleAreas', () {
    test('SHOULD read the handle edges posted by the page', () {
      final areas = SelectionHandleAreas.fromJavaScript([
        [12, 40.5, 60.5, 80.25, 90, 110],
      ]);

      expect(areas?.start, const Rect.fromLTRB(12, 40.5, 12, 60.5));
      expect(areas?.end, const Rect.fromLTRB(80.25, 90, 80.25, 110));
    });

    test('SHOULD mean no selection for a collapsed selection or a malformed message', () {
      expect(SelectionHandleAreas.fromJavaScript([[]]), isNull);
      expect(SelectionHandleAreas.fromJavaScript([]), isNull);
      expect(SelectionHandleAreas.fromJavaScript(['12,40,60,80,90,110']), isNull);
      expect(SelectionHandleAreas.fromJavaScript([[12, 40, 60, 80, 90]]), isNull);
      expect(SelectionHandleAreas.fromJavaScript([[12, 40, 60, 80, 90, null]]), isNull);
    });

    test('SHOULD catch the knob above the start handle and below the end handle', () {
      expect(_selection.contains(const Offset(100, 40 - 21)), isTrue);
      expect(_selection.contains(const Offset(160, 60 + 21)), isTrue);
    });

    test('SHOULD NOT catch a touch beyond the touch radius or between distant handles', () {
      expect(_selection.contains(const Offset(100 - 23, 50)), isFalse);
      expect(_selection.contains(const Offset(160, 60 + 23)), isFalse);
      expect(_selection.contains(const Offset(130, 50)), isFalse);
    });
  });

  group('Native email document', () {
    String buildDocument({required bool isAndroid}) =>
        HtmlViewerDocumentBuilder.buildNativeDocument(
          configuration: const HtmlContentViewerConfiguration(
            content: HtmlContentViewerContent(html: '<p>Hello</p>'),
          ),
          platform: HtmlContentViewerPlatform.mobile,
          isAndroid: isAndroid,
        );

    test('SHOULD report the selection handles on iOS', () {
      expect(
        buildDocument(isAndroid: false),
        contains(HtmlInteraction.selectionHandlesChangedJSChannelName),
      );
    });

    test('SHOULD NOT report the selection handles on Android, whose handles sit outside Flutter', () {
      expect(
        buildDocument(isAndroid: true),
        isNot(contains(HtmlInteraction.selectionHandlesChangedJSChannelName)),
      );
    });
  });
}
