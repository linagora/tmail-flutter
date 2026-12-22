@TestOn('chrome')

import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:core/presentation/views/html_viewer/html_content_viewer_widget.dart';
import 'package:core/presentation/views/html_viewer/html_viewer_document_builder.dart';
import 'package:core/utils/html/html_interaction.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:web/web.dart' as web;

const _email = '<p id="first">Hello brave new world</p>'
    '<p id="second">Another line of text</p>'
    '<p id="rtl" dir="rtl">مرحبا بالعالم الجميل</p>'
    '<div id="wide" style="overflow-x:auto;width:120px;white-space:nowrap">'
    'Some words that are much wider than the box around them</div>'
    '<div id="padded" style="padding-left:80px"><p id="inner">Padded words here</p></div>'
    '<div id="empty"></div>'
    '<div style="zoom:0.5"><p id="zoomed">Zoomed words here</p></div>'
    '<div dir="rtl"><p id="latinInRtl">\n  These plain English words are long enough to wrap over several lines of the narrow frame</p></div>'
    '<p id="arabicInLtr">\n  هذه كلمات عربية طويلة بما يكفي لتمتد على عدة أسطر داخل هذا الإطار الضيق من الصفحة\n  </p>'
    '<p id="mixed">Note שלום לכולם וברוכים הבאים then plain English words that wrap over several lines</p>'
    '<p id="rtlWithLatin" dir="rtl">שלום world עולם</p>'
    '<p id="emoji">😀</p>'
    '<p id="indented">\n&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;Hi,</p>'
    '<p id="rtlMark" dir="rtl">!</p>';

/// The ids of the elements of [_email].
enum _Id { first, second, rtl, wide, padded, inner, empty, zoomed, latinInRtl, arabicInLtr, mixed, rtlWithLatin, emoji, indented, rtlMark }

// Stands in for the bridge of the iOS web view: it keeps every handler call
// as JSON text, which the test page can read across the frame boundary.
const _bridgeStub = '<head><script>const calls = [];'
    'window.handlerCalls = "[]";'
    'window.flutter_inappwebview = {callHandler: function(name, edges) {'
    'calls.push({name: name, edges: edges});'
    'window.handlerCalls = JSON.stringify(calls);'
    '}};</script>';

// Makes the page measure like WebKit while `window.emulateWebKitZoom` is set:
// WebKit leaves a CSS zoom out of the rects it returns, which Chrome scales.
const _webKitZoomStub = '<script>'
    'function zoomFrom(element) { let zoom = 1;'
    'for (; element; element = element.parentElement) zoom *= parseFloat(element.style && element.style.zoom) || 1;'
    'return zoom; }'
    'function unscaled(rect, zoom) {'
    'return new DOMRect(rect.x / zoom, rect.y / zoom, rect.width / zoom, rect.height / zoom); }'
    'const elementRect = Element.prototype.getBoundingClientRect;'
    'Element.prototype.getBoundingClientRect = function() {'
    'const rect = elementRect.call(this);'
    'return window.emulateWebKitZoom ? unscaled(rect, zoomFrom(this)) : rect; };'
    'const rangeRects = Range.prototype.getClientRects;'
    'Range.prototype.getClientRects = function() {'
    'const rects = rangeRects.call(this);'
    'if (!window.emulateWebKitZoom) return rects;'
    'const container = this.startContainer;'
    'const zoom = zoomFrom(container.nodeType === Node.ELEMENT_NODE ? container : container.parentElement);'
    'return Array.from(rects).map(rect => unscaled(rect, zoom)); };'
    '</script>';

// Counts how often the page measures text, in `window.measureCount`.
const _measureCountStub = '<script>'
    'window.measureCount = 0;'
    'const countedRects = Range.prototype.getClientRects;'
    'Range.prototype.getClientRects = function() {'
    'window.measureCount++;'
    'return countedRects.call(this); };'
    '</script>';

// Long enough for a frame to be painted on a busy CI runner.
const _postTimeout = Duration(seconds: 5);
// One frame at 60 Hz, how often the page is checked for a new handler call.
const _pollInterval = Duration(milliseconds: 16);

/// The iOS email document in a frame, with the messages it posts.
class _SelectionPage {
  final web.HTMLIFrameElement frame;
  int _readPosts = 0;

  _SelectionPage(this.frame);

  static Future<_SelectionPage> open({String headScripts = ''}) async {
    final document = HtmlViewerDocumentBuilder.buildNativeDocument(
      configuration: const HtmlContentViewerConfiguration(
        content: HtmlContentViewerContent(html: _email),
      ),
      platform: HtmlContentViewerPlatform.mobile,
      isAndroid: false,
    ).replaceFirst('<head>', '$_bridgeStub$headScripts');

    final frame = web.HTMLIFrameElement()
      ..width = '320'
      ..height = '480'
      ..srcdoc = document.toJS;
    final loaded = Completer<void>();
    frame.addEventListener('load', ((web.Event _) => loaded.complete()).toJS);
    web.document.body!.append(frame);
    await loaded.future;

    addTearDown(() => frame.remove());
    final page = _SelectionPage(frame);
    // The resize observer of the page reports its first size at the first
    // rendering after load: let it pass so it cannot land inside a test.
    await page.nextFrame();
    await page.nextFrame();
    return page;
  }

  /// Resolves at the next animation frame of the page.
  Future<void> nextFrame() {
    final painted = Completer<void>();
    frame.contentWindow!.requestAnimationFrame(((num _) => painted.complete()).toJS);
    return painted.future.timeout(_postTimeout);
  }

  web.Document get document => frame.contentDocument!;

  set emulateWebKitZoom(bool value) => frame.contentWindow!.setProperty('emulateWebKitZoom'.toJS, value.toJS);

  int get measureCount => frame.contentWindow!.getProperty<JSNumber>('measureCount'.toJS).toDartInt;

  web.Selection get _selection => frame.contentWindow!.getSelection()!;

  web.Element element(_Id id) => document.getElementById(id.name)!;

  web.Node _textOf(_Id id) => element(id).firstChild!;

  web.Range select(_Id startId, int startOffset, _Id endId, int endOffset) {
    final range = document.createRange()
      ..setStart(_textOf(startId), startOffset)
      ..setEnd(_textOf(endId), endOffset);
    _selection
      ..removeAllRanges()
      ..addRange(range);
    return range;
  }

  void selectRange(web.Range range) => _selection
    ..removeAllRanges()
    ..addRange(range);

  web.Range textRange(web.Element element) => document.createRange()..selectNodeContents(element.firstChild!);

  web.DOMRect characterRect(_Id id, int offset) => (document.createRange()
        ..setStart(_textOf(id), offset)
        ..setEnd(_textOf(id), offset + 1))
      .getClientRects()
      .item(0)!;

  void clearSelection() => _selection.removeAllRanges();

  void placeCaret(_Id id, int offset) => _selection.collapse(_textOf(id), offset);

  /// Runs [change] and resolves once the page script has handled the [type]
  /// event it fires on [target]: the script listened first, so it has already
  /// requested its report frame, and the frame requested here comes after it.
  Future<void> settle(web.EventTarget target, String type, void Function() change) async {
    final fired = Completer<void>();
    final listener = ((web.Event _) {
      if (!fired.isCompleted) fired.complete();
    }).toJS;
    target.addEventListener(type, listener);
    change();
    await fired.future.timeout(_postTimeout);
    target.removeEventListener(type, listener);
    await nextFrame();
  }

  List<dynamic> get _handlerCalls => jsonDecode(
        frame.contentWindow!.getProperty<JSString>('handlerCalls'.toJS).toDart,
      ) as List;

  /// Waits for the next handler call and returns the edges it posted.
  Future<List<dynamic>> nextPost() async {
    final deadline = DateTime.now().add(_postTimeout);
    while (_handlerCalls.length <= _readPosts) {
      if (DateTime.now().isAfter(deadline)) {
        throw TimeoutException('No selection handles posted', _postTimeout);
      }
      await Future<void>.delayed(_pollInterval);
    }
    final call = _handlerCalls[_readPosts++] as Map;
    expect(call['name'], HtmlInteraction.selectionHandlesChangedJSChannelName);
    return call['edges'] as List;
  }
}

List<double> _rectsOf(web.Range range) {
  final rects = range.getClientRects();
  final first = rects.item(0)!;
  final last = rects.item(rects.length - 1)!;
  return [first.left, first.top, first.bottom, last.right, last.top, last.bottom];
}

List<double> _textEdges(web.Range startText, web.Range endText) {
  final first = startText.getClientRects().item(0)!;
  final endRects = endText.getClientRects();
  final last = endRects.item(endRects.length - 1)!;
  return [first.left, first.top, first.bottom, last.right, last.top, last.bottom];
}

// Chrome snaps each rect to 1/64 px, so one character and the run around it can differ by a fraction of a pixel.
const _edgeTolerance = 0.5;

List<Matcher> _closeToEdges(List<double> edges) => [for (final edge in edges) closeTo(edge, _edgeTolerance)];

void main() {
  group('scriptsReportSelectionHandles', () {
    test('SHOULD post the caret edges at both ends of a one-word selection', () async {
      final page = await _SelectionPage.open();

      final range = page.select(_Id.first, 6, _Id.first, 11);

      expect(await page.nextPost(), _rectsOf(range));
    });

    test('SHOULD post the start on the first line and the end on the last line', () async {
      final page = await _SelectionPage.open();

      final range = page.select(_Id.first, 6, _Id.second, 7);
      final edges = await page.nextPost();

      expect(edges, _rectsOf(range));
      expect(edges[4], greaterThan(edges[1]));
    });

    test('SHOULD put the start handle on the right of right-to-left text', () async {
      final page = await _SelectionPage.open();

      final range = page.select(_Id.rtl, 0, _Id.rtl, 5);
      final edges = await page.nextPost();
      final bounds = range.getBoundingClientRect();

      expect(edges[0], bounds.right);
      expect(edges[3], bounds.left);
    });

    test('SHOULD post once per frame however many changes the frame has', () async {
      final page = await _SelectionPage.open();
      final first = page.select(_Id.first, 6, _Id.first, 11);
      await page.settle(page.document, 'selectionchange', () {
        for (var i = 0; i < 3; i++) {
          page.document.dispatchEvent(web.Event('selectionchange'));
        }
      });
      expect(await page.nextPost(), _rectsOf(first));

      final next = page.select(_Id.second, 0, _Id.second, 7);

      expect(await page.nextPost(), _rectsOf(next));
    });

    test('SHOULD end the selection on the last line with text, not on an empty line start', () async {
      final page = await _SelectionPage.open();

      final edges = (await (() async {
        page.select(_Id.first, 6, _Id.second, 0);
        return page.nextPost();
      })());
      final lineEnd = page.select(_Id.first, 6, _Id.first, 21).getBoundingClientRect();

      expect(edges[3], lineEnd.right);
      expect(edges[4], edges[1]);
    });

    test('SHOULD post an empty list once when the selection collapses, then stay quiet', () async {
      final page = await _SelectionPage.open();
      page.select(_Id.first, 6, _Id.first, 11);
      await page.nextPost();

      page.clearSelection();
      expect(await page.nextPost(), isEmpty);

      await page.settle(page.document, 'selectionchange', () => page.placeCaret(_Id.second, 3));
      final wide = page.element(_Id.wide);
      await page.settle(wide, 'scroll', () => wide.scrollLeft = 30);
      final range = page.select(_Id.second, 0, _Id.second, 7);

      expect(await page.nextPost(), _rectsOf(range));
    });

    test('SHOULD post the moved handles when the selected content scrolls', () async {
      final page = await _SelectionPage.open();
      page.select(_Id.wide, 0, _Id.wide, 4);
      final before = await page.nextPost();

      page.element(_Id.wide).scrollLeft = 30;
      final after = await page.nextPost();

      expect(after[0], closeTo((before[0] as num) - 30, 0.5));
      expect(after[3], closeTo((before[3] as num) - 30, 0.5));
    });

    test('SHOULD post the moved handles when content above the selection grows', () async {
      final page = await _SelectionPage.open();
      page.select(_Id.second, 0, _Id.second, 7);
      final before = await page.nextPost();

      final banner = page.document.createElement('div') as web.HTMLElement
        ..style.height = '50px';
      final first = page.element(_Id.first);
      first.parentNode!.insertBefore(banner, first);
      final after = await page.nextPost();

      expect(after[1], closeTo((before[1] as num) + 50, 0.5));
      expect(after[4], closeTo((before[4] as num) + 50, 0.5));
    });

    test('SHOULD measure the handles on the text, not on the border box of a fully selected element', () async {
      final page = await _SelectionPage.open();
      final padded = page.element(_Id.padded);

      page.selectRange(page.document.createRange()
        ..setStartBefore(padded)
        ..setEndAfter(padded));

      final inner = page.textRange(page.element(_Id.inner));
      expect(await page.nextPost(), _textEdges(inner, inner));
    });

    test('SHOULD start on the next text WHEN the start sits after the last child of an element', () async {
      final page = await _SelectionPage.open();

      page.selectRange(page.document.createRange()
        ..setStart(page.element(_Id.first), 1)
        ..setEnd(page.element(_Id.second).firstChild!, 7));

      final second = page.document.createRange()
        ..setStart(page.element(_Id.second).firstChild!, 0)
        ..setEnd(page.element(_Id.second).firstChild!, 7);
      expect(await page.nextPost(), _textEdges(second, second));
    });

    test('SHOULD end on the last text inside an element WHEN the end sits after its last child', () async {
      final page = await _SelectionPage.open();

      page.selectRange(page.document.createRange()
        ..setStart(page.element(_Id.second).firstChild!, 0)
        ..setEnd(page.element(_Id.inner), 1));

      expect(await page.nextPost(), _textEdges(page.textRange(page.element(_Id.second)), page.textRange(page.element(_Id.inner))));
    });

    test('SHOULD end on the text before an element WHEN the end sits inside an element without text', () async {
      final page = await _SelectionPage.open();

      page.selectRange(page.document.createRange()
        ..setStart(page.element(_Id.second).firstChild!, 0)
        ..setEnd(page.element(_Id.empty), 0));

      expect(await page.nextPost(), _textEdges(page.textRange(page.element(_Id.second)), page.textRange(page.element(_Id.inner))));
    });

    test('SHOULD post an empty list WHEN the selection moves onto an element without text', () async {
      final page = await _SelectionPage.open();
      page.select(_Id.first, 0, _Id.first, 5);
      await page.nextPost();
      final empty = page.element(_Id.empty);

      page.selectRange(page.document.createRange()
        ..setStartBefore(empty)
        ..setEndAfter(empty));

      expect(await page.nextPost(), isEmpty);
    });

    test('SHOULD end on the left of right-to-left text WHEN the selection starts in left-to-right text', () async {
      final page = await _SelectionPage.open();

      final range = page.select(_Id.second, 0, _Id.rtl, 5);
      final edges = await page.nextPost();

      final rects = range.getClientRects();
      final first = rects.item(0)!;
      final rtlSelected = page.textRange(page.element(_Id.rtl))..setEnd(page.element(_Id.rtl).firstChild!, 5);
      final last = rtlSelected.getClientRects().item(0)!;
      expect(edges.sublist(0, 3), [first.left, first.top, first.bottom]);
      expect(edges.sublist(3), [last.left, last.top, last.bottom]);
    });

    test('SHOULD take the sides from left-to-right text inside a right-to-left element', () async {
      final page = await _SelectionPage.open();

      final range = page.select(_Id.latinInRtl, 0, _Id.latinInRtl, 60);
      final edges = await page.nextPost();

      expect(edges, _rectsOf(range));
      expect(edges[4], greaterThan(edges[1]));
    });

    test('SHOULD take the sides from right-to-left text inside a left-to-right element', () async {
      final page = await _SelectionPage.open();

      final range = page.select(_Id.arabicInLtr, 0, _Id.arabicInLtr, 70);
      final edges = await page.nextPost();

      final rects = range.getClientRects();
      final first = rects.item(0)!;
      final last = rects.item(rects.length - 1)!;
      expect(edges, [first.right, first.top, first.bottom, last.left, last.top, last.bottom]);
      expect(edges[4], greaterThan(edges[1]));
    });

    test('SHOULD start on the right of a right-to-left run WHEN the selection starts inside it and ends lines lower', () async {
      final page = await _SelectionPage.open();

      page.select(_Id.mixed, 5, _Id.mixed, 70);
      final edges = await page.nextPost();

      final first = page.characterRect(_Id.mixed, 5);
      final last = page.characterRect(_Id.mixed, 69);
      expect(edges.sublist(0, 3), _closeToEdges([first.right, first.top, first.bottom]));
      expect(edges.sublist(3), _closeToEdges([last.right, last.top, last.bottom]));
      expect(edges[4], greaterThan(edges[1]));
    });

    test('SHOULD end on the left of a right-to-left run WHEN the selection ends inside it', () async {
      final page = await _SelectionPage.open();

      page.select(_Id.mixed, 0, _Id.mixed, 9);
      final edges = await page.nextPost();

      final first = page.characterRect(_Id.mixed, 0);
      final last = page.characterRect(_Id.mixed, 8);
      expect(edges, _closeToEdges([first.left, first.top, first.bottom, last.left, last.top, last.bottom]));
    });

    test('SHOULD start on the right and end on the left of a right-to-left line that holds a left-to-right word', () async {
      final page = await _SelectionPage.open();

      page.select(_Id.rtlWithLatin, 0, _Id.rtlWithLatin, 15);
      final edges = await page.nextPost();

      final first = page.characterRect(_Id.rtlWithLatin, 0);
      final last = page.characterRect(_Id.rtlWithLatin, 14);
      expect(edges, _closeToEdges([first.right, first.top, first.bottom, last.left, last.top, last.bottom]));
    });

    test('SHOULD start on the left of an indent of non-breaking spaces WHEN collapsed white space comes before it', () async {
      final page = await _SelectionPage.open();

      page.select(_Id.indented, 0, _Id.indented, 12);
      final edges = await page.nextPost();

      final first = page.characterRect(_Id.indented, 1);
      final last = page.characterRect(_Id.indented, 11);
      expect(edges, _closeToEdges([first.left, first.top, first.bottom, last.right, last.top, last.bottom]));
    });

    test('SHOULD end on the left of right-to-left text WHEN collapsed white space comes after it', () async {
      final page = await _SelectionPage.open();
      final length = page.element(_Id.arabicInLtr).textContent!.length;

      final range = page.select(_Id.arabicInLtr, 0, _Id.arabicInLtr, length);
      final edges = await page.nextPost();

      final rects = range.getClientRects();
      final last = page.characterRect(_Id.arabicInLtr, length - 4);
      expect(edges.sublist(3), _closeToEdges([last.left, last.top, last.bottom]));
      expect(edges[0], rects.item(0)!.right);
    });

    test('SHOULD start on the right and end on the left WHEN one right-to-left letter is selected at each end', () async {
      final page = await _SelectionPage.open();

      page.select(_Id.rtl, 19, _Id.rtlWithLatin, 1);
      final edges = await page.nextPost();

      final first = page.characterRect(_Id.rtl, 19);
      final last = page.characterRect(_Id.rtlWithLatin, 0);
      expect(edges, _closeToEdges([first.right, first.top, first.bottom, last.left, last.top, last.bottom]));
    });

    test('SHOULD take the side of one selected letter from the letter, not from its paragraph', () async {
      final page = await _SelectionPage.open();
      final latinLength = page.element(_Id.latinInRtl).textContent!.length;

      page.select(_Id.latinInRtl, latinLength - 1, _Id.arabicInLtr, 4);
      final edges = await page.nextPost();

      final first = page.characterRect(_Id.latinInRtl, latinLength - 1);
      final last = page.characterRect(_Id.arabicInLtr, 3);
      expect(edges, _closeToEdges([first.left, first.top, first.bottom, last.left, last.top, last.bottom]));
    });

    test('SHOULD take the side of one selected punctuation mark from its paragraph', () async {
      final page = await _SelectionPage.open();

      page.select(_Id.rtl, 0, _Id.rtlMark, 1);
      final edges = await page.nextPost();

      final last = page.characterRect(_Id.rtlMark, 0);
      expect(edges.sublist(3), _closeToEdges([last.left, last.top, last.bottom]));
    });

    for (final digit in ['٣', '۴']) {
      test('SHOULD end on the right of the single digit $digit in a right-to-left paragraph', () async {
        final page = await _SelectionPage.open();
        page.element(_Id.rtlMark).textContent = digit;

        page.select(_Id.rtl, 0, _Id.rtlMark, 1);
        final edges = await page.nextPost();

        final last = page.characterRect(_Id.rtlMark, 0);
        expect(edges.sublist(3), _closeToEdges([last.right, last.top, last.bottom]));
      });
    }

    test('SHOULD end on the left of a space between right-to-left words of a left-to-right paragraph', () async {
      final page = await _SelectionPage.open();

      page.select(_Id.arabicInLtr, 3, _Id.arabicInLtr, 7);
      final edges = await page.nextPost();

      final last = page.characterRect(_Id.arabicInLtr, 6);
      expect(edges.sublist(3), _closeToEdges([last.left, last.top, last.bottom]));
    });

    test('SHOULD NOT search for the outer character WHEN it is visible', () async {
      final page = await _SelectionPage.open(headScripts: _measureCountStub);
      page.element(_Id.first).textContent = 'a' * 1000;

      page.select(_Id.first, 0, _Id.first, 1000);
      await page.nextPost();

      expect(page.measureCount, lessThan(10));
    });

    test('SHOULD NOT measure each character of a long zero-width run', () async {
      final page = await _SelectionPage.open(headScripts: _measureCountStub);
      page.element(_Id.first).textContent = 'Hi${'\u200c' * 1000}';

      page.select(_Id.first, 0, _Id.first, 1002);
      final edges = await page.nextPost();

      expect(page.measureCount, lessThan(50));
      expect(edges[3], closeTo(page.characterRect(_Id.first, 1).right, _edgeTolerance));
    });

    test('SHOULD post both edges of a single emoji', () async {
      final page = await _SelectionPage.open();

      final range = page.select(_Id.emoji, 0, _Id.emoji, 2);

      expect(await page.nextPost(), _rectsOf(range));
    });

    test('SHOULD post the handles where they are drawn inside content scaled with a CSS zoom', () async {
      final page = await _SelectionPage.open();

      page.select(_Id.zoomed, 0, _Id.zoomed, 6);

      final zoomed = page.document.createRange()
        ..setStart(page.element(_Id.zoomed).firstChild!, 0)
        ..setEnd(page.element(_Id.zoomed).firstChild!, 6);
      expect(await page.nextPost(), _textEdges(zoomed, zoomed));
    });

    test('SHOULD scale the handles by the CSS zoom WHEN the engine leaves the zoom out of its rects, as WebKit does', () async {
      final page = await _SelectionPage.open(headScripts: _webKitZoomStub);

      page.emulateWebKitZoom = true;
      page.select(_Id.zoomed, 0, _Id.zoomed, 6);
      final edges = await page.nextPost();
      page.emulateWebKitZoom = false;

      final zoomed = page.textRange(page.element(_Id.zoomed))..setEnd(page.element(_Id.zoomed).firstChild!, 6);
      final drawn = _textEdges(zoomed, zoomed);
      for (var i = 0; i < drawn.length; i++) {
        expect(edges[i], closeTo(drawn[i], 0.5), reason: 'edge $i');
      }
    });
  });
}
