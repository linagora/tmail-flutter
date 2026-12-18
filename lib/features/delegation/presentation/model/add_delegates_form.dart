import 'package:equatable/equatable.dart';
import 'package:get/get_utils/get_utils.dart';
import 'package:jmap_dart_client/jmap/mail/email/email_address.dart';
import 'package:model/extensions/email_address_extension.dart';
import 'package:tmail_ui_user/features/delegation/domain/model/add_delegates_result.dart';
import 'package:tmail_ui_user/main/utils/app_utils.dart';

/// Why a typed or picked address cannot become a delegate.
enum DelegateAddressRefusal {
  invalid,
  otherDomain,
  /// A typed domain that may still grow into the own one: Add stays off, with no message yet.
  unfinishedOwnDomain,
  teamMailbox,
  yourself,
  alreadyDelegate,
  alreadyPicked,
  submitting,
}

/// The last refused address and why, shown under the field.
typedef RefusedDelegateAddress = ({DelegateAddressRefusal reason, String address});

bool isWellFormedDelegateAddress(String address) => GetUtils.isEmail(address) || AppUtils.isEmailLocalhost(address);

/// An address picked in the add dialog. [isRejected] once the server refused it.
class DelegateCandidate with EquatableMixin {
  final EmailAddress emailAddress;
  final bool isRejected;

  const DelegateCandidate(this.emailAddress, {this.isRejected = false});

  String get username => emailAddress.emailAddress;

  @override
  List<Object?> get props => [emailAddress, isRejected];
}

class AddDelegatesForm with EquatableMixin {
  final List<DelegateCandidate> candidates;
  final bool isSubmitting;

  /// Text typed in the field but not yet a chip.
  final String pendingAddress;

  final RefusedDelegateAddress? refusal;

  /// Chips dropped once the team mailbox list loaded, kept apart so the typed address keeps its refusal.
  final bool hasDroppedTeamMailboxes;

  /// False lets the new delegates send only on my behalf.
  final bool sendAs;

  const AddDelegatesForm({
    this.candidates = const [],
    this.isSubmitting = false,
    this.pendingAddress = '',
    this.refusal,
    this.hasDroppedTeamMailboxes = false,
    this.sendAs = true,
  });

  bool get canAdd {
    if (candidates.any((candidate) => candidate.isRejected)) return false;
    final typedAddress = pendingAddress.trim();
    if (typedAddress.isEmpty) return candidates.isNotEmpty;
    // Add picks the typed address first, so it must be one the pick can accept.
    return isWellFormedDelegateAddress(typedAddress.toLowerCase()) && !_isRefused(typedAddress);
  }

  /// An address that is already a chip still lets Add send the chips.
  bool _isRefused(String address) =>
      refusal?.address == address && refusal?.reason != DelegateAddressRefusal.alreadyPicked;

  AddDelegatesForm copyWith({
    List<DelegateCandidate>? candidates,
    bool? isSubmitting,
    String? pendingAddress,
    RefusedDelegateAddress? refusal,
    bool? hasDroppedTeamMailboxes,
    bool? sendAs,
    bool clearRefusal = false,
  }) {
    return AddDelegatesForm(
      candidates: candidates ?? this.candidates,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      pendingAddress: pendingAddress ?? this.pendingAddress,
      refusal: clearRefusal ? null : refusal ?? this.refusal,
      hasDroppedTeamMailboxes: !clearRefusal && (hasDroppedTeamMailboxes ?? this.hasDroppedTeamMailboxes),
      sendAs: sendAs ?? this.sendAs,
    );
  }

  @override
  List<Object?> get props => [candidates, isSubmitting, pendingAddress, refusal, hasDroppedTeamMailboxes, sendAs];
}

/// What a tap on Add led to.
sealed class AddDelegatesSubmission {
  const AddDelegatesSubmission();
}

/// A repeat tap while a request runs, or nothing to send.
class AddDelegatesIgnored extends AddDelegatesSubmission {
  const AddDelegatesIgnored();
}

/// The request failed, so its outcome on the server is unknown.
class AddDelegatesFailed extends AddDelegatesSubmission {
  /// The urgent handler already showed the error, so the caller shows nothing more.
  final bool wasRoutedAsUrgent;

  const AddDelegatesFailed({this.wasRoutedAsUrgent = false});
}

class AddDelegatesSucceeded extends AddDelegatesSubmission {
  final AddDelegatesResult result;

  const AddDelegatesSucceeded(this.result);
}
