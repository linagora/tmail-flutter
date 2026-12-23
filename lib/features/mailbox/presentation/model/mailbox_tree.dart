
import 'dart:collection';

import 'package:collection/collection.dart';
import 'package:core/utils/mail/mail_address.dart';
import 'package:equatable/equatable.dart';
import 'package:jmap_dart_client/jmap/core/unsigned_int.dart';
import 'package:jmap_dart_client/jmap/mail/mailbox/mailbox.dart';
import 'package:model/extensions/presentation_mailbox_extension.dart' as model_mailbox;
import 'package:model/mailbox/expand_mode.dart';
import 'package:model/mailbox/presentation_mailbox.dart';
import 'package:model/mailbox/select_mode.dart';
import 'package:tmail_ui_user/features/mailbox/presentation/extensions/presentation_mailbox_extension.dart';
import 'package:tmail_ui_user/main/routes/route_navigation.dart';

import 'mailbox_node.dart';

typedef NodeQuery = bool Function(MailboxNode node);

class MailboxTree with EquatableMixin {
  MailboxNode root;
  MailboxTree(this.root);

  MailboxNode? findNode(NodeQuery nodeQuery) {
    MailboxNode? result;
    final queue = ListQueue<MailboxNode>();
    queue.addLast(root);
    while (queue.isNotEmpty) {
      final currentNode = queue.removeFirst();
      if (nodeQuery(currentNode)) {
        result = currentNode;
        break;
      }
      currentNode.childrenItems?.forEach((child) {
        queue.addLast(child);
      });
    }
    return result;
  }

  List<MailboxNode> findNodes(NodeQuery nodeQuery) {
    final listResult = List<MailboxNode>.empty(growable: true);
    final queue = ListQueue<MailboxNode>();
    queue.addLast(root);
    while (queue.isNotEmpty) {
      final currentNode = queue.removeFirst();
      if (nodeQuery(currentNode)) {
        listResult.add(currentNode);
      }
      currentNode.childrenItems?.forEach((child) {
        queue.addLast(child);
      });
    }
    return listResult;
  }

  MailboxNode? updateExpandedNode(MailboxNode selectedNode, ExpandMode newExpandMode) {
    var matchedNode = findNode((node) => node.item.id == selectedNode.item.id);
    matchedNode?.expandMode = newExpandMode;
    return matchedNode;
  }

  MailboxNode? updateSelectedNode(MailboxNode selectedNode, SelectMode newSelectMode) {
    var matchedNode = findNode((node) => node.item.id == selectedNode.item.id);
    matchedNode?.selectMode = newSelectMode;
    return matchedNode;
  }

  void updateNodesUIMode({SelectMode? selectMode, ExpandMode? expandMode}) {
    if (selectMode == null && expandMode == null) {
      return;
    }
    final queue = ListQueue<MailboxNode>();
    queue.addLast(root);
    while (queue.isNotEmpty) {
      final currentNode = queue.removeFirst();
      if (expandMode != null) {
        currentNode.expandMode = expandMode;
      }
      if (selectMode != null) {
        currentNode.selectMode = selectMode;
      }
      currentNode.childrenItems?.forEach((child) {
        queue.addLast(child);
      });
    }
  }

  bool updateMailboxNameById(MailboxId mailboxId, MailboxName mailboxName) {
    final matchedNode = findNode((node) => node.item.id == mailboxId);
    if (matchedNode != null) {
      matchedNode.item = matchedNode.item.copyWith(name: mailboxName);
      return true;
    }
    return false;
  }

  bool updateMailboxUnreadCountById(MailboxId mailboxId, int unreadCount) {
    final matchedNode = findNode((node) => node.item.id == mailboxId);
    if (matchedNode != null) {
      final currentUnreadCount = matchedNode.item.unreadEmails?.value.value ?? 0;
      final updatedUnreadCount = currentUnreadCount + unreadCount;
      if (updatedUnreadCount < 0) return true;
      matchedNode.item = matchedNode.item.copyWith(
        unreadEmails: UnreadEmails(UnsignedInt(updatedUnreadCount)),
      );
      return true;
    }
    return false;
  }

  bool updateMailboxTotalEmailsCountById(MailboxId mailboxId, int totalEmailsCount) {
    final matchedNode = findNode((node) => node.item.id == mailboxId);
    if (matchedNode != null) {
      final currentTotalEmailsCount = matchedNode.item.totalEmails?.value.value ?? 0;
      final updatedTotalEmailsCount = currentTotalEmailsCount + totalEmailsCount;
      if (updatedTotalEmailsCount < 0) return true;
      matchedNode.item = matchedNode.item.copyWith(
        totalEmails: TotalEmails(UnsignedInt(updatedTotalEmailsCount)),
      );
      return true;
    }
    return false;
  }

  String? getNodePath(MailboxId mailboxId, String pathSeparator) {
    final matchedNode = findNode((node) => node.item.id == mailboxId);
    if (matchedNode == null) {
      return null;
    }
    String path = '';
    if (currentContext != null) {
      path = matchedNode.item.getDisplayName(currentContext!);
    } else {
      path = '${matchedNode.item.name?.name}';
    }

    var parentId = matchedNode.item.parentId;

    while(parentId != null) {
      var parentNode = findNode((node) => node.item.id == parentId);
      if (parentNode == null) {
        break;
      }
      if (currentContext != null) {
        path = '${parentNode.item.getDisplayName(currentContext!)}$pathSeparator$path';
      } else {
        path = '${parentNode.item.name?.name}$pathSeparator$path';
      }
      parentId = parentNode.item.parentId;
    }
    return path;
  }

  /// Server names (not translated) from under the team root, each percent-encoded, joined with `.`.
  String? getSubaddressDetailUnderTeamRoot(PresentationMailbox mailbox) {
    final chain = _ancestorChainToTop(mailbox);
    if (chain == null || !chain.last.isTeamMailboxRoot) return null;
    return _joinEncodedServerNames(chain.take(chain.length - 1));
  }

  /// Server names (not translated) from the top-level folder down, each percent-encoded, joined with `.`.
  String? getSubaddressDetail(PresentationMailbox mailbox) {
    final chain = _ancestorChainToTop(mailbox);
    return chain == null ? null : _joinEncodedServerNames(chain);
  }

  /// The folder then its ancestors, matched by namespace too since two namespaces may share an id.
  /// Null when one is unknown or the parent chain loops, so no wrong address is built.
  List<PresentationMailbox>? _ancestorChainToTop(PresentationMailbox mailbox) {
    final namespace = mailbox.namespace?.value;
    final chain = <PresentationMailbox>[];
    final visitedIds = <MailboxId>{};
    MailboxId? currentId = mailbox.id;
    while (currentId != null) {
      if (!visitedIds.add(currentId)) return null;
      final current = findNode((node) =>
          node.item.id == currentId && node.item.namespace?.value == namespace)?.item;
      if (current == null) return null;
      chain.add(current);
      currentId = current.parentId;
    }
    return chain;
  }

  static String? _joinEncodedServerNames(Iterable<PresentationMailbox> childToTop) {
    final names = childToTop.map((mailbox) => mailbox.name?.name ?? '').toList().reversed;
    if (names.isEmpty || !names.every(model_mailbox.PresentationMailboxExtension.isSubaddressableName)) return null;
    return names.map(MailAddress.customUriEncode).join('.');
  }

  List<MailboxNode>? getAncestorList(MailboxNode mailboxNode) {
    var parentId = mailboxNode.item.parentId;
    List<MailboxNode> ancestor = <MailboxNode>[];
    while(parentId != null) {
      final parentNode = findNode((node) => node.item.id == parentId);
      if (parentNode == null) {
        break;
      }
      ancestor.add(parentNode);
      parentId = parentNode.item.parentId;
    }
    return ancestor.isNotEmpty ? ancestor : null;
  }

  Map<Role, PresentationMailbox> get mapPresentationMailboxByRole {
    if (root.childrenItems?.isNotEmpty == true) {
      final listPresentationMailboxHasRole = root.childrenItems!
        .where((node) => node.item.role != null)
        .map((node) => node.item)
        .toList();

      return {
        for (var mailbox in listPresentationMailboxHasRole)
          mailbox.role!: mailbox
      };
    } else {
      return {};
    }
  }

  MailboxNode? findNodeOnFirstLevel(NodeQuery nodeQuery) => root.childrenItems?.firstWhereOrNull(nodeQuery);

  @override
  List<Object?> get props => [root];
}