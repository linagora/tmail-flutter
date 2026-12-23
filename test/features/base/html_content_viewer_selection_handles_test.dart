import 'package:core/presentation/views/html_viewer/html_content_viewer_widget.dart';
import 'package:core/presentation/views/html_viewer/selection_handle_drag_gesture_recognizer.dart';
import 'package:core/utils/html/html_interaction.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
// The web view packages are reached through `core`, which owns the dependency.
// ignore: depend_on_referenced_packages
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_inappwebview_platform.dart';

const _handlePoint = Offset(160, 70);
const _awayPoint = Offset(130, 200);
// A one-word selection on the second line, as the page script posts it.
const _selectionEdges = [100, 40, 60, 160, 40, 60];

/// Answers the calls the viewer makes on its web view, and keeps the
/// JavaScript handlers it registers so a test can post page messages.
class _FakeWebViewController extends Fake implements InAppWebViewController {
  final Map<String, JavaScriptHandlerCallback> handlers = {};

  // Wider than the 390 px view, so the viewer turns on sideways scrolling.
  static const _contentMetrics = {
    'scrollWidth': 800,
    'offsetWidth': 390,
    'scrollHeight': 500,
  };

  @override
  dynamic noSuchMethod(Invocation invocation) {
    switch (invocation.memberName) {
      case #loadData:
        return Future<void>.value();
      case #addJavaScriptHandler:
        handlers[invocation.namedArguments[#handlerName] as String] =
            invocation.namedArguments[#callback] as JavaScriptHandlerCallback;
        return null;
      case #evaluateJavascript:
        final source = invocation.namedArguments[#source] as String;
        final metric = _contentMetrics.keys.where(source.contains).firstOrNull;
        return Future<dynamic>.value(_contentMetrics[metric]);
      case #dispose:
        return null;
    }
    return super.noSuchMethod(invocation);
  }

  void postSelectionHandles(List<num> edges) =>
      handlers[HtmlInteraction.selectionHandlesChangedJSChannelName]!([edges]);
}

class _CapturingInAppWebViewPlatform extends FakeInAppWebViewPlatform {
  PlatformInAppWebViewWidgetCreationParams? params;

  @override
  PlatformInAppWebViewWidget createPlatformInAppWebViewWidget(
    PlatformInAppWebViewWidgetCreationParams params,
  ) {
    this.params = params;
    return super.createPlatformInAppWebViewWidget(params);
  }
}

void main() {
  late _CapturingInAppWebViewPlatform webViewPlatform;

  setUp(() {
    webViewPlatform = _CapturingInAppWebViewPlatform();
    InAppWebViewPlatform.instance = webViewPlatform;
  });

  Set<Factory<OneSequenceGestureRecognizer>> currentRecognizers() =>
      webViewPlatform.params!.gestureRecognizers!;

  Set<Type> currentRecognizerTypes() =>
      currentRecognizers().map((factory) => factory.type).toSet();

  T createRecognizer<T extends OneSequenceGestureRecognizer>() {
    final recognizer = currentRecognizers()
        .firstWhere((factory) => factory.type == T)
        .constructor() as T;
    addTearDown(recognizer.dispose);
    return recognizer;
  }

  bool webViewTakesTouchAt(Offset position) =>
      createRecognizer<SelectionHandleDragGestureRecognizer>()
          .isPointerAllowed(PointerDownEvent(position: position));

  Future<_FakeWebViewController> createWebView(WidgetTester tester) async {
    final controller = _FakeWebViewController();
    webViewPlatform.params!.onWebViewCreated!(controller);
    await tester.pump();
    return controller;
  }

  Future<_FakeWebViewController> pumpViewer(WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: HtmlContentViewer(
            configuration: HtmlContentViewerConfiguration(
              content: HtmlContentViewerContent(html: '<p>Hello there</p>'),
            ),
          ),
        ),
      ),
    ));
    return createWebView(tester);
  }

  group('HtmlContentViewer on iOS', () {
    testWidgets(
      'SHOULD let the web view take a touch on a selection handle once the page reports the selection',
      (tester) async {
        final controller = await pumpViewer(tester);
        expect(webViewTakesTouchAt(_handlePoint), isFalse);

        controller.postSelectionHandles(_selectionEdges);

        expect(webViewTakesTouchAt(_handlePoint), isTrue);
        expect(webViewTakesTouchAt(_awayPoint), isFalse);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets(
      'SHOULD give touches back to the scroll view once the selection collapses',
      (tester) async {
        final controller = await pumpViewer(tester);
        controller.postSelectionHandles(_selectionEdges);

        controller.postSelectionHandles([]);

        expect(webViewTakesTouchAt(_handlePoint), isFalse);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets(
      'SHOULD forget the reported handles when a new web view loads the document',
      (tester) async {
        final controller = await pumpViewer(tester);
        controller.postSelectionHandles(_selectionEdges);

        await createWebView(tester);

        expect(webViewTakesTouchAt(_handlePoint), isFalse);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets(
      'SHOULD keep the handle drag and the 100 ms long-press when wide content turns on sideways scrolling',
      (tester) async {
        final controller = await pumpViewer(tester);
        expect(currentRecognizerTypes(), {
          LongPressGestureRecognizer,
          SelectionHandleDragGestureRecognizer,
        });

        webViewPlatform.params!.onLoadStop!(controller, null);
        await tester.pumpAndSettle();
        controller.postSelectionHandles(_selectionEdges);

        expect(currentRecognizerTypes(), {
          LongPressGestureRecognizer,
          SelectionHandleDragGestureRecognizer,
          HorizontalDragGestureRecognizer,
        });
        expect(
          createRecognizer<LongPressGestureRecognizer>().deadline,
          const Duration(milliseconds: 100),
        );
        expect(webViewTakesTouchAt(_handlePoint), isTrue);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );
  });

  group('HtmlContentViewer on Android', () {
    testWidgets(
      'SHOULD keep its own recognizers and not listen to the selection, whose handles Flutter never sees',
      (tester) async {
        final controller = await pumpViewer(tester);

        expect(currentRecognizerTypes(), {
          LongPressGestureRecognizer,
          ScaleGestureRecognizer,
        });
        expect(createRecognizer<LongPressGestureRecognizer>().deadline, kLongPressTimeout);
        expect(
          controller.handlers.keys,
          isNot(contains(HtmlInteraction.selectionHandlesChangedJSChannelName)),
        );
      },
      variant: TargetPlatformVariant.only(TargetPlatform.android),
    );
  });
}
