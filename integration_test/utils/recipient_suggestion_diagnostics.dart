import 'package:contact/contact/autocomplete/autocomplete_tmail_contact_method.dart';
import 'package:contact/contact/autocomplete/autocomplete_tmail_contact_response.dart';
import 'package:contact/contact/model/contact_filter.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:patrol/patrol.dart';
import 'package:tmail_ui_user/features/composer/presentation/widgets/recipient_suggestion_item_widget.dart';

import 'jmap/jmap_test_client.dart';

// debugPrint: app logs do not reach the CI console.
Future<void> printRecipientSuggestionDiag(
  PatrolIntegrationTester $,
  PatrolFinder field,
  String query,
) async {
  final typed = field
      .$(EditableText)
      .evaluate()
      .map((element) => (element.widget as EditableText).controller.text)
      .toList();
  final shown = $(RecipientSuggestionItemWidget)
      .evaluate()
      .map((element) =>
          (element.widget as RecipientSuggestionItemWidget).emailAddress.email)
      .toList();
  debugPrintSynchronously(
    '[RECIPIENT DIAG ${DateTime.now().toUtc().toIso8601String()}] '
    'query="$query" typed=$typed shown=$shown '
    'server=${await _serverSuggestions(query)}',
  );
}

Future<String> _serverSuggestions(String query) async {
  try {
    final client = await JmapTestClient.current();
    final response = await client.execute(
      AutoCompleteTMailContactMethod(client.accountId, ContactFilter(query)),
      AutoCompleteTMailContactResponse.deserialize,
    );
    return '[${response.list.map((contact) => contact.emailAddress).join(', ')}]';
  } catch (e) {
    return 'server read failed: $e';
  }
}
