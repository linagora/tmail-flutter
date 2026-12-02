@TestOn('browser')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:universal_html/html.dart' as html;
import 'package:workplace/presentation/intent_client/hidden_iframe_drive_intent_host.dart';

void main() {
  test('opens a hidden iframe and removes it on close', () async {
    final host = HiddenIframeDriveIntentHost();
    final href = Uri.parse('about:blank');

    await host.open(href, onPageLoadFailed: (_) {}, onRendererGone: () {});
    final iframe = html.document.querySelector('iframe[aria-hidden="true"]');

    expect(iframe, isNotNull);
    expect(iframe!.style.width, '0px');
    expect(iframe.tabIndex, -1);

    await host.close();
    expect(html.document.querySelector('iframe[aria-hidden="true"]'), isNull);
    await host.close();
  });

  test('owns no message without an iframe source', () async {
    final host = HiddenIframeDriveIntentHost();
    await host.open(Uri.parse('about:blank'), onPageLoadFailed: (_) {}, onRendererGone: () {});

    final fromWindow = html.MessageEvent('message', data: 'x', origin: Uri.base.origin);

    expect(host.ownsMessage(null), isFalse);
    expect(host.ownsMessage(fromWindow), isFalse);
    await host.close();
  });
}
