import 'package:jmap_dart_client/jmap/mail/mailbox/mailbox.dart';
import 'package:jmap_dart_client/jmap/mail/mailbox/namespace.dart';
import 'package:model/mailbox/mailbox_state.dart';
import 'package:model/mailbox/presentation_mailbox.dart';
import 'package:model/mailbox/mailbox_constants.dart';
import 'package:model/mailbox/select_mode.dart';

extension PresentationMailboxExtension on PresentationMailbox {

  bool get isActivated => state == MailboxState.activated;

  bool hasParentId() => parentId != null && parentId!.id.value.isNotEmpty;

  bool hasRole() => role != null && role!.value.isNotEmpty;

  bool get isDefault => hasRole();

  bool get isPersonal => namespace == null || namespace == Namespace('Personal');

  bool get isTeamMailboxes => !isPersonal && !hasParentId();

  bool get isChildOfTeamMailboxes => !isPersonal && hasParentId();

  /// Root of a TMail team mailbox (namespace `TeamMailbox[...]`): a pure
  /// container whose mails live in its children. Unlike [isTeamMailboxes], it
  /// excludes top-level folders shared through ACL (namespace `Delegated[...]`).
  bool get isTeamMailboxRoot =>
      isTeamMailboxes &&
      (namespace?.value.startsWith(teamMailboxNamespacePrefix) ?? false);

  String get countUnReadEmailsAsString {
    if (countUnreadEmails <= 0) return '';
    return countUnreadEmails <= 999 ? '$countUnreadEmails' : '999+';
  }

  int get countUnreadEmails => unreadEmails?.value.value.toInt() ?? 0;

  int get countTotalEmails => totalEmails?.value.value.toInt() ?? 0;

  bool get isInbox => role == PresentationMailbox.roleInbox;

  bool get isSpam => role == PresentationMailbox.roleSpam || role == PresentationMailbox.roleJunk;

  bool get isFavorite => role == PresentationMailbox.roleFavorite;

  bool get isActionRequired => role == PresentationMailbox.roleActionRequired;

  bool get isVirtualFolder => isFavorite || isActionRequired;

  bool get isTrash => isTrashPersonal || isTrashTeamMailbox;

  bool get isTrashPersonal =>
      isPersonal && role == PresentationMailbox.roleTrash;

  bool _isTeamMailboxWithRole(String role) =>
      isChildOfTeamMailboxes &&
      name?.name.toLowerCase() == role.toLowerCase();

  /// Stricter version of [_isTeamMailboxWithRole] that additionally checks
  /// the parent is a team-root node (no parentId), ensuring only first-level
  /// system folders match — not nested user subfolders like Team/Project/Trash.
  bool isFirstLevelTeamSystemFolder(
    Map<MailboxId, PresentationMailbox> mailboxMap,
    String role,
  ) {
    if (!_isTeamMailboxWithRole(role)) return false;
    final parent = parentId != null ? mailboxMap[parentId] : null;
    return parent?.isTeamMailboxes == true;
  }

  bool get isTrashTeamMailbox =>
      _isTeamMailboxWithRole(PresentationMailbox.trashRole);

  bool get isEmptyableTrash =>
      isTrashPersonal ||
      (isTrashTeamMailbox && myRights?.mayRemoveItems == true);

  bool get isDrafts {
    if (isPersonal) {
      return role == PresentationMailbox.roleDrafts;
    } else {
      return isDraftsTeamMailbox;
    }
  }

  bool get isDraftsTeamMailbox =>
      _isTeamMailboxWithRole(PresentationMailbox.draftsRole);

  bool get isTemplates {
    if (isPersonal) {
      return role == PresentationMailbox.roleTemplates;
    } else {
      return isTemplatesTeamMailbox;
    }
  }

  bool get isTemplatesTeamMailbox =>
      _isTeamMailboxWithRole(PresentationMailbox.templatesRole);

  bool get isSent => role == PresentationMailbox.roleSent;

  bool get isOutbox => name?.name == PresentationMailbox.outboxRole || role == PresentationMailbox.roleOutbox;

  bool get isOutgoingMailbox => isSent || isDrafts || isOutbox;

  static const List<String> _ruleActionForbiddenTeamSystemFolders = [
    PresentationMailbox.outboxRole,
    PresentationMailbox.draftsRole,
    PresentationMailbox.templatesRole,
  ];

  /// A subfolder of an excluded folder is excluded too: dropping only the
  /// parent would make the tree builder show the subfolder at the root.
  bool isValidRuleActionTarget(Map<MailboxId, PresentationMailbox> mailboxMap) {
    final visitedIds = <MailboxId>{};
    PresentationMailbox? mailbox = this;
    while (mailbox != null && visitedIds.add(mailbox.id)) {
      if (!mailbox._isAllowedRuleActionFolder(mailboxMap)) return false;
      mailbox = mailboxMap[mailbox.parentId];
    }
    return true;
  }

  bool _isAllowedRuleActionFolder(Map<MailboxId, PresentationMailbox> mailboxMap) {
    if (isPersonal) {
      return !isOutbox && !isDrafts && !isTemplates;
    }
    return role != PresentationMailbox.roleOutbox &&
        !_ruleActionForbiddenTeamSystemFolders
            .any((folder) => isFirstLevelTeamSystemFolder(mailboxMap, folder));
  }

  bool get isArchive => role == PresentationMailbox.roleArchive;

  bool get canArchiveMessage => !isArchive && !isChildOfTeamMailboxes;

  bool get isRecovered => role == PresentationMailbox.roleRecovered;

  bool get isSubscribedMailbox => isSubscribed != null && isSubscribed?.value == true;

  bool get isSubaddressingAllowed => rights != null && rights?[anyoneIdentifier]?.contains(postingRight) == true;

  static const List<String> _teamSystemFolderNames = [
    PresentationMailbox.inboxRole,
    PresentationMailbox.sentRole,
    PresentationMailbox.trashRole,
    PresentationMailbox.templatesRole,
    PresentationMailbox.outboxRole,
    PresentationMailbox.draftsRole,
    PresentationMailbox.junkRole,
    PresentationMailbox.spamRole,
    PresentationMailbox.archiveRole,
  ];

  /// Templates is excluded at any depth: the composer trusts its content as the user's own.
  bool isSubaddressableTeamFolder(Map<MailboxId, PresentationMailbox> mailboxMap) {
    final isInTeamMailbox = namespace?.value.startsWith(teamMailboxNamespacePrefix) ?? false;
    if (!isInTeamMailbox || isTeamMailboxRoot || isTemplatesTeamMailbox) return false;
    return !_teamSystemFolderNames
        .any((folder) => isFirstLevelTeamSystemFolder(mailboxMap, folder));
  }

  /// James rejects or misroutes (to INBOX for `+`) a detail with any other character, has no SMTPUTF8,
  /// and URL-decodes the detail, so `%` is left out too.
  static final _subaddressUnsafeCharacter = RegExp(r"[^A-Za-z0-9!#$&'*/=?^_`{|}~-]");

  static bool isSubaddressSafeName(String? name) =>
      name != null && name.isNotEmpty && !_subaddressUnsafeCharacter.hasMatch(name);

  /// False when a folder up to the team root or the top is unknown, loops or has an unsafe name.
  /// The team root's name is not part of the detail, so it is not checked.
  bool hasSubaddressSafePath(Map<MailboxId, PresentationMailbox> mailboxMap) {
    final visitedIds = <MailboxId>{};
    PresentationMailbox? mailbox = this;
    while (mailbox != null && !mailbox.isTeamMailboxRoot) {
      if (!visitedIds.add(mailbox.id) || !isSubaddressSafeName(mailbox.name?.name)) return false;
      final parentId = mailbox.parentId;
      if (parentId == null) return true;
      mailbox = mailboxMap[parentId];
    }
    return mailbox != null;
  }

  bool mayAdministerRights(String userEmail) {
    final user = userEmail.toLowerCase();
    return rights?.entries.any((entry) =>
        entry.key.toLowerCase() == user &&
        entry.value?.contains(administerRight) == true) ?? false;
  }

  bool get allowedToDisplayCountOfUnreadEmails => !(isTrash || isSpam || isDrafts || isTemplates || isSent) && countUnreadEmails > 0;

  bool get allowedToDisplayCountOfTotalEmails => (isTrash || isSpam || isDrafts) && countTotalEmails > 0;

  bool get allowedHasEmptyAction => (isTrash || isSpam) && countTotalEmails > 0;

  bool get isDeletePermanentlyEnabled =>
      isTrash == true || isDrafts == true || isSpam == true;

  String get countTotalEmailsAsString {
    if (countTotalEmails <= 0) return '';
    return countTotalEmails <= 999 ? '$countTotalEmails' : '999+';
  }

  String get emailTeamMailBoxes {
    final name = namespace?.value ?? '';
    if (name.isNotEmpty == true &&
        name.indexOf('[') > 0 &&
        name.indexOf(']') > name.indexOf('[')) {
      return name.substring(name.indexOf('[') + 1, name.indexOf(']'));
    }
    return name;
  }

  bool get allowedToDisplay => isSubscribedMailbox || isDefault;

  MailboxId? get mailboxId {
    if (id == PresentationMailbox.unifiedMailbox.id) {
      return null;
    } else {
      return id;
    }
  }

  bool get pushNotificationDeactivated => isOutbox || isSent || isDrafts || isTrash || isSpam;

  PresentationMailbox toPresentationMailboxWithMailboxPath(String mailboxPath) {
    return PresentationMailbox(
      id,
      name: name,
      parentId: parentId,
      role: role,
      sortOrder: sortOrder,
      totalEmails: totalEmails,
      unreadEmails: unreadEmails,
      totalThreads: totalThreads,
      unreadThreads: unreadThreads,
      myRights: myRights,
      isSubscribed: isSubscribed,
      selectMode: selectMode,
      mailboxPath: mailboxPath,
      state: state,
      namespace: namespace,
      displayName: displayName,
      rights: rights
    );
  }

  PresentationMailbox withDisplayName(String? displayName) {
    return PresentationMailbox(
      id,
      name: name,
      parentId: parentId,
      role: role,
      sortOrder: sortOrder,
      totalEmails: totalEmails,
      unreadEmails: unreadEmails,
      totalThreads: totalThreads,
      unreadThreads: unreadThreads,
      myRights: myRights,
      isSubscribed: isSubscribed,
      selectMode: selectMode,
      mailboxPath: mailboxPath,
      state: state,
      namespace: namespace,
      displayName: displayName,
      rights: rights
    );
  }

  PresentationMailbox withMailboxSate(MailboxState newMailboxState) {
    return PresentationMailbox(
      id,
      name: name,
      parentId: parentId,
      role: role,
      sortOrder: sortOrder,
      totalEmails: totalEmails,
      unreadEmails: unreadEmails,
      totalThreads: totalThreads,
      unreadThreads: unreadThreads,
      myRights: myRights,
      isSubscribed: isSubscribed,
      selectMode: selectMode,
      mailboxPath: mailboxPath,
      state: newMailboxState,
      namespace: namespace,
      displayName: displayName,
      rights: rights
    );
  }

  Mailbox toMailbox() {
    return Mailbox(
      id: id,
      name: name,
      parentId: parentId,
      role: role,
      sortOrder: sortOrder,
      totalEmails: totalEmails,
      unreadEmails: unreadEmails,
      totalThreads: totalThreads,
      unreadThreads: unreadThreads,
      myRights: myRights,
      isSubscribed: isSubscribed,
      namespace: namespace,
      rights: rights
    );
  }

  PresentationMailbox toggleSelectPresentationMailbox() {
    return PresentationMailbox(
      id,
      name: name,
      parentId: parentId,
      role: role,
      sortOrder: sortOrder,
      totalEmails: totalEmails,
      unreadEmails: unreadEmails,
      totalThreads: totalThreads,
      unreadThreads: unreadThreads,
      myRights: myRights,
      isSubscribed: isSubscribed,
      mailboxPath: mailboxPath,
      selectMode: selectMode == SelectMode.INACTIVE ? SelectMode.ACTIVE : SelectMode.INACTIVE,
      state: state,
      namespace: namespace,
      displayName: displayName,
      rights: rights
    );
  }

  PresentationMailbox toSelectedPresentationMailbox({required SelectMode selectMode}) {
    return PresentationMailbox(
      id,
      name: name,
      parentId: parentId,
      role: role,
      sortOrder: sortOrder,
      totalEmails: totalEmails,
      unreadEmails: unreadEmails,
      totalThreads: totalThreads,
      unreadThreads: unreadThreads,
      myRights: myRights,
      isSubscribed: isSubscribed,
      mailboxPath: mailboxPath,
      selectMode: selectMode,
      state: state,
      namespace: namespace,
      displayName: displayName,
      rights: rights
    );
  }
}