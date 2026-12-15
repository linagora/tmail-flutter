import 'package:jmap_dart_client/jmap/mail/email/individual_header_identifier.dart';
import 'package:jmap_dart_client/jmap/mail/email/keyword_identifier.dart';
import 'package:labels/model/label.dart';
import 'package:model/email/email_action_type.dart';

/// Whether the account has restricted distribution: [on] when its labels hold
/// the `dr` one, [off] without the labels capability or once its labels are
/// known without it, [unknown] while they are not known.
enum RestrictedDistributionStatus { on, off, unknown }

/// Restricted distribution: recipients can read and answer an email, never
/// forward it, print it nor edit it as a new email.
class RestrictedDistribution {
  RestrictedDistribution._();

  /// Keyword of a restricted email and of the label that turns the feature on.
  static const String keyword = 'dr';

  static final KeyWordIdentifier keywordIdentifier = KeyWordIdentifier(keyword);

  /// Read by the server at delivery to put [keyword] on each local copy.
  static final IndividualHeaderIdentifier header =
      IndividualHeaderIdentifier.asText('X-Twake-Restricted-Distribution');

  static const String headerValue = 'true';

  static const Set<EmailActionType> forbiddenActions = {
    EmailActionType.forward,
    EmailActionType.printAll,
    EmailActionType.editAsNewEmail,
  };

  // IMAP clients may store the keyword as `DR`.
  static bool _isRestrictedKeyword(String? value) =>
      value?.toLowerCase() == keyword;

  static bool isRestrictedLabel(Label label) =>
      _isRestrictedKeyword(label.keyword?.value);

  static bool hasRestrictedKeyword(Map<KeyWordIdentifier, bool>? keywords) =>
      keywords?.entries.any(
        (entry) => entry.value && _isRestrictedKeyword(entry.key.value),
      ) ??
      false;

  /// [labels] is null while the labels of the account are not known.
  static RestrictedDistributionStatus status({
    required bool hasLabelsCapability,
    required List<Label>? labels,
  }) {
    if (!hasLabelsCapability) return RestrictedDistributionStatus.off;
    if (labels == null) return RestrictedDistributionStatus.unknown;
    return labels.any(isRestrictedLabel)
        ? RestrictedDistributionStatus.on
        : RestrictedDistributionStatus.off;
  }

  /// The composer option: null when not offered, else whether it is on. Offered
  /// once the account has the feature, or while on, so that it can be turned off.
  static bool? composerOption({
    required RestrictedDistributionStatus status,
    required bool isRestricted,
  }) =>
      status == RestrictedDistributionStatus.on || isRestricted ? isRestricted : null;

  /// Fails closed: while the status is unknown, the keyword alone restricts.
  static bool isRestrictedEmail(
    Map<KeyWordIdentifier, bool>? keywords,
    RestrictedDistributionStatus status,
  ) =>
      status != RestrictedDistributionStatus.off &&
      hasRestrictedKeyword(keywords);

  static bool isActionAllowed(
    EmailActionType action, {
    required bool isRestrictedEmail,
  }) =>
      !isRestrictedEmail || !forbiddenActions.contains(action);

  static List<EmailActionType> allowedActions(
    List<EmailActionType> actions, {
    required bool isRestrictedEmail,
  }) =>
      isRestrictedEmail
          ? actions.where((action) => !forbiddenActions.contains(action)).toList()
          : actions;
}
