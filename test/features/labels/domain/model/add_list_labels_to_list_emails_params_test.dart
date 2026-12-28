import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/mail/email/email.dart';
import 'package:jmap_dart_client/jmap/mail/email/keyword_identifier.dart';
import 'package:labels/model/label.dart';
import 'package:tmail_ui_user/features/labels/domain/model/add_list_labels_to_list_emails_params.dart';

void main() {
  final workLabel = Label(id: Id('label-1'), keyword: KeyWordIdentifier('work'), displayName: 'Work');
  final drLabel = Label(id: Id('label-2'), keyword: KeyWordIdentifier('dr'), displayName: 'Restricted');
  final upperCaseDrLabel = Label(id: Id('label-3'), keyword: KeyWordIdentifier('DR'), displayName: 'Restricted upper');

  AddListLabelsToListEmailsParams paramsWith(List<Label> labels) => AddListLabelsToListEmailsParams(
        labels: labels,
        emailIds: [EmailId(Id('email-1'))],
        onSync: (_, __, {bool shouldRemove = false}) {},
      );

  group('AddListLabelsToListEmailsParams', () {
    test('should write and show every ordinary label', () {
      final params = paramsWith([workLabel]);

      expect(params.labelKeywords, [KeyWordIdentifier('work')]);
      expect(params.labelDisplays, ['Work']);
    });

    test('should not write nor show the restricted distribution label in any case', () {
      final params = paramsWith([drLabel, workLabel, upperCaseDrLabel]);

      expect(params.labelKeywords, [KeyWordIdentifier('work')]);
      expect(params.labelDisplays, ['Work']);
    });

    test('should have no keyword to write when only the restricted distribution label is chosen', () {
      final params = paramsWith([drLabel]);

      expect(params.labelKeywords, isEmpty);
      expect(params.labelDisplays, isEmpty);
    });
  });
}
