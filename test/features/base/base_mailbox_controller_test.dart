import 'package:core/data/network/config/dynamic_url_interceptors.dart';
import 'package:core/presentation/resources/image_paths.dart';
import 'package:core/presentation/utils/app_toast.dart';
import 'package:core/presentation/utils/responsive_utils.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/core/session/session.dart';
import 'package:jmap_dart_client/jmap/mail/mailbox/mailbox.dart';
import 'package:jmap_dart_client/jmap/mail/mailbox/namespace.dart';
import 'package:model/mailbox/expand_mode.dart';
import 'package:model/mailbox/presentation_mailbox.dart';
import 'package:model/mailbox/select_mode.dart';
import 'package:tmail_ui_user/features/base/base_mailbox_controller.dart';
import 'package:tmail_ui_user/features/base/extensions/handle_mailbox_action_type_extension.dart';
import 'package:tmail_ui_user/features/base/extensions/toggle_mailbox_expand_with_scroll_extension.dart';
import 'package:tmail_ui_user/features/caching/caching_manager.dart';
import 'package:tmail_ui_user/features/home/data/exceptions/session_exceptions.dart';
import 'package:tmail_ui_user/features/login/data/network/interceptors/authorization_interceptors.dart';
import 'package:tmail_ui_user/features/login/domain/usecases/delete_authority_oidc_interactor.dart';
import 'package:tmail_ui_user/features/login/domain/usecases/delete_credential_interactor.dart';
import 'package:tmail_ui_user/features/mailbox/domain/state/move_mailbox_state.dart';
import 'package:tmail_ui_user/features/mailbox/presentation/model/mailbox_categories.dart';
import 'package:tmail_ui_user/features/mailbox/presentation/model/mailbox_actions.dart';
import 'package:tmail_ui_user/features/mailbox/presentation/model/mailbox_node.dart';
import 'package:tmail_ui_user/features/mailbox/presentation/model/mailbox_sidebar_category_tree_source_resolver.dart';
import 'package:tmail_ui_user/features/mailbox/presentation/model/mailbox_tree.dart';
import 'package:tmail_ui_user/features/mailbox/presentation/model/mailbox_tree_builder.dart';
import 'package:tmail_ui_user/features/mailbox_creator/domain/usecases/verify_name_interactor.dart';
import 'package:tmail_ui_user/features/manage_account/data/local/language_cache_manager.dart';
import 'package:tmail_ui_user/features/manage_account/domain/usecases/log_out_oidc_interactor.dart';
import 'package:tmail_ui_user/main/bindings/network/binding_tag.dart';
import 'package:tmail_ui_user/main/utils/toast_manager.dart';
import 'package:tmail_ui_user/main/utils/twake_app_manager.dart';
import 'package:uuid/uuid.dart';

import '../../fixtures/account_fixtures.dart';
import '../../fixtures/session_fixtures.dart';
import 'base_controller_test.mocks.dart';

class _TestMailboxController extends BaseMailboxController {
  _TestMailboxController() : super(TreeBuilder(), VerifyNameInteractor());

  PresentationMailbox? destinationMailbox;
  MailboxActions? destinationMailboxAction;
  MailboxId? destinationMailboxId;
  @override
  Future<PresentationMailbox?> pickDestinationMailbox({
    required AccountId accountId,
    required Session session,
    required MailboxActions mailboxActions,
    required MailboxId mailboxIdSelected,
  }) async {
    destinationMailboxAction = mailboxActions;
    destinationMailboxId = mailboxIdSelected;
    return destinationMailbox;
  }
}


void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _TestMailboxController controller;

  setUpAll(() {
    Get.put<CachingManager>(MockCachingManager());
    Get.put<LanguageCacheManager>(MockLanguageCacheManager());
    Get.put<AuthorizationInterceptors>(MockAuthorizationInterceptors());
    Get.put<AuthorizationInterceptors>(
      MockAuthorizationInterceptors(),
      tag: BindingTag.isolateTag,
    );
    Get.put<DynamicUrlInterceptors>(MockDynamicUrlInterceptors());
    Get.put<DeleteCredentialInteractor>(MockDeleteCredentialInteractor());
    Get.put<LogoutOidcInteractor>(MockLogoutOidcInteractor());
    Get.put<DeleteAuthorityOidcInteractor>(MockDeleteAuthorityOidcInteractor());
    Get.put<AppToast>(MockAppToast());
    Get.put<ImagePaths>(MockImagePaths());
    Get.put<ResponsiveUtils>(MockResponsiveUtils());
    Get.put<Uuid>(MockUuid());
    Get.put<ToastManager>(MockToastManager());
    Get.put<TwakeAppManager>(MockTwakeAppManager());
    Get.testMode = true;
  });

  setUp(() {
    controller = _TestMailboxController();
  });

  group('BaseMailboxController::toggleMailboxFolder', () {
    for (final scenario in [
      (
        description: 'should expand node and return EXPAND when node is collapsed',
        initialMode: ExpandMode.COLLAPSE,
        expectedMode: ExpandMode.EXPAND,
      ),
      (
        description: 'should collapse node and return COLLAPSE when node is expanded',
        initialMode: ExpandMode.EXPAND,
        expectedMode: ExpandMode.COLLAPSE,
      ),
    ]) {
      test(scenario.description, () {
        final node = _buildNodeWithChild(
          MailboxId(Id('1')),
          expandMode: scenario.initialMode,
        );
        controller.defaultMailboxTree.value = _buildTreeWith(node);

        final newExpandMode = controller.toggleMailboxFolder(node);

        expect(newExpandMode, scenario.expectedMode);
        expect(node.expandMode, scenario.expectedMode);
      });
    }

    test('should toggle node belonging to the personal tree', () {
      final node = _buildNodeWithChild(MailboxId(Id('1')));
      controller.personalMailboxTree.value = _buildTreeWith(node);

      expect(controller.toggleMailboxFolder(node), ExpandMode.EXPAND);
      expect(node.expandMode, ExpandMode.EXPAND);
    });

    test('should toggle node belonging to the team mailboxes tree', () {
      final node = _buildNodeWithChild(MailboxId(Id('1')));
      controller.teamMailboxesTree.value = _buildTreeWith(node);

      expect(controller.toggleMailboxFolder(node), ExpandMode.EXPAND);
      expect(node.expandMode, ExpandMode.EXPAND);
    });

    test('should update only the first tree containing the mailbox', () {
      final (defaultNode, personalNode) = _putSameMailboxInTwoTrees(controller);

      expect(controller.toggleMailboxFolder(defaultNode), ExpandMode.EXPAND);
      expect(defaultNode.expandMode, ExpandMode.EXPAND);
      expect(personalNode.expandMode, ExpandMode.COLLAPSE);
    });

    test('should return null when node belongs to no tree', () {
      final node = _buildNodeWithChild(MailboxId(Id('1')));

      expect(controller.toggleMailboxFolder(node), isNull);
      expect(node.expandMode, ExpandMode.COLLAPSE);
    });
  });

  group('BaseMailboxController::selectMailboxNode', () {
    test('should toggle the selected node mode', () {
      final node = _buildNodeWithChild(MailboxId(Id('1')));
      controller.personalMailboxTree.value = _buildTreeWith(node);

      controller.selectMailboxNode(node);
      expect(node.selectMode, SelectMode.ACTIVE);

      controller.selectMailboxNode(node);
      expect(node.selectMode, SelectMode.INACTIVE);
    });

    test('should select node belonging to the team mailboxes tree', () {
      final node = _buildNodeWithChild(MailboxId(Id('1')));
      controller.teamMailboxesTree.value = _buildTreeWith(node);

      controller.selectMailboxNode(node);

      expect(node.selectMode, SelectMode.ACTIVE);
    });

    test('should update only the first tree containing the mailbox', () {
      final (defaultNode, personalNode) = _putSameMailboxInTwoTrees(controller);

      controller.selectMailboxNode(defaultNode);

      expect(defaultNode.selectMode, SelectMode.ACTIVE);
      expect(personalNode.selectMode, SelectMode.INACTIVE);
    });

    test('should not mutate node when it belongs to no tree', () {
      final node = _buildNodeWithChild(MailboxId(Id('1')));

      controller.selectMailboxNode(node);

      expect(node.selectMode, SelectMode.INACTIVE);
    });
  });

  group('BaseMailboxController::unAllSelectedMailboxNode', () {
    test('should clear selections in every mailbox tree', () {
      final defaultNode = MailboxNode(
        PresentationMailbox(MailboxId(Id('default'))),
        selectMode: SelectMode.ACTIVE,
      );
      final personalNode = MailboxNode(
        PresentationMailbox(MailboxId(Id('personal'))),
        selectMode: SelectMode.ACTIVE,
      );
      final teamNode = MailboxNode(
        PresentationMailbox(MailboxId(Id('team'))),
        selectMode: SelectMode.ACTIVE,
      );
      final defaultChild = MailboxNode(
        PresentationMailbox(MailboxId(Id('default-child'))),
        selectMode: SelectMode.ACTIVE,
      );
      defaultNode.addChildNode(defaultChild);
      controller.defaultMailboxTree.value = _buildTreeWith(defaultNode);
      controller.personalMailboxTree.value = _buildTreeWith(personalNode);
      controller.teamMailboxesTree.value = _buildTreeWith(teamNode);

      controller.unAllSelectedMailboxNode();

      expect(
        [defaultNode, defaultChild, personalNode, teamNode]
            .map((node) => node.selectMode),
        everyElement(SelectMode.INACTIVE),
      );
    });
  });

  group('BaseMailboxController::toggleMailboxCategories', () {
    test('initializes every registered category as expanded', () {
      final categoryExpandModes = controller.mailboxCategoriesExpandMode.value;

      for (final category in MailboxCategories.values) {
        expect(category.getExpandMode(categoryExpandModes), ExpandMode.EXPAND);
      }
    });

    test('should toggle only the given category', () {
      final newExpandMode = controller.toggleMailboxCategories(
        MailboxCategories.personalFolders,
      );
      final categoriesExpandMode = controller.mailboxCategoriesExpandMode.value;

      expect(
        (
          newExpandMode: newExpandMode,
          personalFolders: MailboxCategories.personalFolders.getExpandMode(
            categoriesExpandMode,
          ),
          exchange: MailboxCategories.exchange.getExpandMode(
            categoriesExpandMode,
          ),
          teamMailboxes: MailboxCategories.teamMailboxes.getExpandMode(
            categoriesExpandMode,
          ),
        ),
        (
          newExpandMode: ExpandMode.COLLAPSE,
          personalFolders: ExpandMode.COLLAPSE,
          exchange: ExpandMode.EXPAND,
          teamMailboxes: ExpandMode.EXPAND,
        ),
      );
    });

    test('should toggle the category back to its previous mode', () {
      controller.toggleMailboxCategories(MailboxCategories.teamMailboxes);

      final newExpandMode = controller.toggleMailboxCategories(
        MailboxCategories.teamMailboxes,
      );

      expect(newExpandMode, ExpandMode.EXPAND);
      expect(
        MailboxCategories.teamMailboxes.getExpandMode(
          controller.mailboxCategoriesExpandMode.value,
        ),
        ExpandMode.EXPAND,
      );
    });
  });

  group('MailboxSidebarCategoryTreeSourceResolver', () {
    const sourceResolver = MailboxSidebarCategoryTreeSourceResolver();

    test('registers every category with its matching roots and tree depth', () {
      final defaultNode = _buildNodeWithChild(MailboxId(Id('default')));
      final personalNode = _buildNodeWithChild(MailboxId(Id('personal')));
      final teamNode = _buildNodeWithChild(MailboxId(Id('team')));
      controller.defaultMailboxTree.value = _buildTreeWith(defaultNode);
      controller.personalMailboxTree.value = _buildTreeWith(personalNode);
      controller.teamMailboxesTree.value = _buildTreeWith(teamNode);

      final sources = sourceResolver.resolve(controller);

      expect(
        sources
            .map((source) => (
              category: source.category,
              root: source.roots.single,
              isFolderCategory: source.isFolderCategory,
              initialDepth: source.initialDepth,
            ))
            .toList(),
        [
          (
            category: MailboxCategories.exchange,
            root: defaultNode,
            isFolderCategory: false,
            initialDepth: 0,
          ),
          (
            category: MailboxCategories.personalFolders,
            root: personalNode,
            isFolderCategory: true,
            initialDepth: 1,
          ),
          (
            category: MailboxCategories.teamMailboxes,
            root: teamNode,
            isFolderCategory: true,
            initialDepth: 1,
          ),
        ],
      );
    });

    test('reflects the category expansion state without mutating old state', () {
      final previousExpandModes = controller.mailboxCategoriesExpandMode.value;

      controller.toggleMailboxCategories(MailboxCategories.personalFolders);

      final sources = sourceResolver.resolve(controller);
      final personalSource = sources.firstWhere(
        (source) => source.category == MailboxCategories.personalFolders,
      );

      expect(personalSource.isExpanded, isFalse);
      expect(
        MailboxCategories.personalFolders.getExpandMode(previousExpandModes),
        ExpandMode.EXPAND,
      );
    });
  });

  group('BaseMailboxController::getListMailboxNameInParentMailbox', () {
    test('should return names at root level from every tree when parent has no parentId', () {
      controller.defaultMailboxTree.value = _buildTreeWith(
        _namedNode(MailboxId(Id('1')), MailboxName('Inbox')),
      );
      controller.personalMailboxTree.value = _buildTreeWith(
        _namedNode(MailboxId(Id('2')), MailboxName('Work')),
      );
      controller.teamMailboxesTree.value = _buildTreeWith(
        _namedNode(MailboxId(Id('3')), MailboxName('Team')),
      );

      final names = controller.getListMailboxNameInParentMailbox(
        PresentationMailbox(MailboxId(Id('99'))),
      );

      expect(names, ['Inbox', 'Work', 'Team']);
    });

    test('should skip mailboxes without a name', () {
      final root = MailboxNode.root();
      root.addChildNode(_namedNode(MailboxId(Id('1')), MailboxName('Inbox')));
      root.addChildNode(MailboxNode(PresentationMailbox(MailboxId(Id('2')))));
      controller.defaultMailboxTree.value = MailboxTree(root);

      final names = controller.getListMailboxNameInParentMailbox(
        PresentationMailbox(MailboxId(Id('99'))),
      );

      expect(names, ['Inbox']);
    });

    test('should return the children names of the parent node', () {
      final parentNode = _namedNode(MailboxId(Id('1')), MailboxName('Work'));
      parentNode.addChildNode(_namedNode(
        MailboxId(Id('11')),
        MailboxName('Reports'),
        parentId: MailboxId(Id('1')),
      ));
      parentNode.addChildNode(_namedNode(
        MailboxId(Id('12')),
        MailboxName('Invoices'),
        parentId: MailboxId(Id('1')),
      ));
      controller.personalMailboxTree.value = _buildTreeWith(parentNode);

      final names = controller.getListMailboxNameInParentMailbox(
        PresentationMailbox(MailboxId(Id('11')), parentId: MailboxId(Id('1'))),
      );

      expect(names, ['Reports', 'Invoices']);
    });

    test('should return an empty list when the parent node is not found', () {
      final names = controller.getListMailboxNameInParentMailbox(
        PresentationMailbox(
          MailboxId(Id('11')),
          parentId: MailboxId(Id('unknown')),
        ),
      );

      expect(names, isEmpty);
    });
  });

  group('ToggleMailboxExpandWithScrollExtension', () {
    test('should toggle the folder when the item is not laid out yet', () {
      final node = _buildNodeWithChild(MailboxId(Id('1')));
      controller.defaultMailboxTree.value = _buildTreeWith(node);

      controller.toggleMailboxFolderWithScroll(
        node,
        ScrollController(),
        GlobalKey(),
      );

      expect(node.expandMode, ExpandMode.EXPAND);
    });

    test('should toggle the category when the item is not laid out yet', () {
      controller.toggleMailboxCategoriesWithScroll(
        MailboxCategories.personalFolders,
        ScrollController(),
        GlobalKey(),
      );

      expect(
        MailboxCategories.personalFolders.getExpandMode(
          controller.mailboxCategoriesExpandMode.value,
        ),
        ExpandMode.COLLAPSE,
      );
    });
  });

  group('BaseMailboxController::moveMailboxAction', () {
    final selectedDestination = _namedMailbox(
      MailboxId(Id('destination')),
      MailboxName('Destination'),
    );
    for (final scenario in [
      (
        description: 'should forward a selected mailbox destination to the move callback',
        picked: selectedDestination,
        expectedDestination: selectedDestination,
      ),
      (
        description: 'should map the unified mailbox destination to null',
        picked: PresentationMailbox.unifiedMailbox,
        expectedDestination: null,
      ),
    ]) {
      test(scenario.description, () async {
        final sourceMailbox = _namedMailbox(
          MailboxId(Id('source')),
          MailboxName('Source'),
        );
        controller.destinationMailbox = scenario.picked;
        PresentationMailbox? destinationMailbox;

        await controller.moveMailboxAction(
          sourceMailbox,
          accountId: AccountFixtures.aliceAccountId,
          session: SessionFixtures.aliceSession,
          onMovingMailboxAction: (_, destination) => destinationMailbox = destination,
        );

        expect(controller.destinationMailboxAction, MailboxActions.move);
        expect(controller.destinationMailboxId, sourceMailbox.id);
        expect(destinationMailbox, scenario.expectedDestination);
      });
    }

    for (final scenario in [
      (
        description: 'should not open the picker without an account',
        accountId: null,
        session: SessionFixtures.aliceSession,
        exceptionType: NotFoundAccountIdException,
      ),
      (
        description: 'should not open the picker without a session',
        accountId: AccountFixtures.aliceAccountId,
        session: null,
        exceptionType: NotFoundSessionException,
      ),
    ]) {
      test(scenario.description, () async {
        var callbackCalls = 0;

        await controller.moveMailboxAction(
          _namedMailbox(MailboxId(Id('source')), MailboxName('Source')),
          accountId: scenario.accountId,
          session: scenario.session,
          onMovingMailboxAction: (_, __) => callbackCalls++,
        );

        expect(controller.destinationMailboxAction, isNull);
        expect(callbackCalls, 0);
        await Future<void>.delayed(Duration.zero);
        final failure = controller.viewState.value.fold(
          (failure) => failure,
          (_) => fail('Expected move mailbox failure'),
        );
        expect(failure, isA<MoveMailboxFailure>());
        expect(
          (failure as MoveMailboxFailure).exception.runtimeType,
          scenario.exceptionType,
        );
      });
    }
  });

  group('BaseMailboxController::moveFolderContentAction', () {
    test('should forward the destination picker result to the move callback', () async {
      final sourceMailbox = _namedMailbox(
        MailboxId(Id('source')),
        MailboxName('Source'),
      );
      final destination = _namedMailbox(
        MailboxId(Id('destination')),
        MailboxName('Destination'),
      );
      controller.destinationMailbox = destination;
      PresentationMailbox? currentMailbox;
      PresentationMailbox? destinationMailbox;

      await controller.moveFolderContentAction(
        accountId: AccountFixtures.aliceAccountId,
        session: SessionFixtures.aliceSession,
        mailboxSelected: sourceMailbox,
        onMoveFolderContentAction: (current, selectedDestination) {
          currentMailbox = current;
          destinationMailbox = selectedDestination;
        },
      );

      expect(
        (
          action: controller.destinationMailboxAction,
          mailboxId: controller.destinationMailboxId,
          currentMailbox: currentMailbox,
          destinationMailbox: destinationMailbox,
        ),
        (
          action: MailboxActions.moveFolderContent,
          mailboxId: sourceMailbox.id,
          currentMailbox: sourceMailbox,
          destinationMailbox: destination,
        ),
      );
    });

    test('should not invoke the move callback when the picker is cancelled', () async {
      var callbackCalls = 0;

      await controller.moveFolderContentAction(
        accountId: AccountFixtures.aliceAccountId,
        session: SessionFixtures.aliceSession,
        mailboxSelected: _namedMailbox(
          MailboxId(Id('source')),
          MailboxName('Source'),
        ),
        onMoveFolderContentAction: (_, __) => callbackCalls++,
      );

      expect(controller.destinationMailboxAction, MailboxActions.moveFolderContent);
      expect(callbackCalls, 0);
    });
  });

  group('HandleMailboxActionTypeExtension::getMailboxSubAddress', () {
    final teamNamespace = Namespace('TeamMailbox[team@example.com]');
    final teamRoot = PresentationMailbox(
      MailboxId(Id('team-root')),
      name: MailboxName('team'),
      namespace: teamNamespace,
    );
    final project = PresentationMailbox(
      MailboxId(Id('project')),
      name: MailboxName('Project'),
      parentId: teamRoot.id,
      namespace: teamNamespace,
    );
    final archive = PresentationMailbox(
      MailboxId(Id('archive')),
      name: MailboxName('Archive'),
      parentId: project.id,
      namespace: teamNamespace,
    );
    final work = PresentationMailbox(
      MailboxId(Id('work')),
      name: MailboxName('Work'),
    );

    setUp(() {
      controller.teamMailboxesTree.value = MailboxTree(MailboxNode.root()
        ..childrenItems = [teamRoot, project, archive].map(MailboxNode.new).toList());
      controller.personalMailboxTree.value = _buildTreeWith(MailboxNode(work));
    });

    test('should build a team folder sub-address on the team address, not the user one', () {
      expect(
        controller.getMailboxSubAddress(archive, 'bob@example.com'),
        '<team+Project.Archive@example.com>',
      );
    });

    test('should build a personal folder sub-address on the user address', () {
      expect(
        controller.getMailboxSubAddress(work, 'bob@example.com'),
        '<bob+Work@example.com>',
      );
    });

    const encodedDetailByPath = {
      ['Reports']: 'Reports',
      ['My Folder']: 'My%20Folder',
      ['Công việc']: 'C%C3%B4ng%20vi%E1%BB%87c',
      ['a+b']: 'a%2Bb',
      ['x@y']: 'x%40y',
      ["d'été (2026)"]: 'd%27%C3%A9t%C3%A9%20%282026%29',
      ['Dự án', 'Công việc']: 'D%E1%BB%B1%20%C3%A1n.C%C3%B4ng%20vi%E1%BB%87c',
    };

    List<PresentationMailbox> foldersOf(List<String> path, {PresentationMailbox? under}) {
      final folders = <PresentationMailbox>[];
      for (final name in path) {
        folders.add(PresentationMailbox(
          MailboxId(Id('folder-${folders.length}')),
          name: MailboxName(name),
          parentId: folders.isEmpty ? under?.id : folders.last.id,
          namespace: under?.namespace,
        ));
      }
      return folders;
    }

    MailboxTree treeOf(List<PresentationMailbox> mailboxes) =>
        MailboxTree(MailboxNode.root()..childrenItems = mailboxes.map(MailboxNode.new).toList());

    encodedDetailByPath.forEach((path, encodedDetail) {
      test('should percent-encode each name of ${path.join(' > ')} in a personal and a team sub-address', () {
        final personalFolders = foldersOf(path);
        final teamFolders = foldersOf(path, under: teamRoot);
        controller.personalMailboxTree.value = treeOf(personalFolders);
        controller.teamMailboxesTree.value = treeOf([teamRoot, ...teamFolders]);

        expect(
          controller.getMailboxSubAddress(personalFolders.last, 'bob@example.com'),
          '<bob+$encodedDetail@example.com>',
        );
        expect(
          controller.getMailboxSubAddress(teamFolders.last, 'bob@example.com'),
          '<team+$encodedDetail@example.com>',
        );
      });
    });

    test('should throw instead of building a wrong address when the folder path is unknown', () {
      final unknownTeamFolder = PresentationMailbox(
        MailboxId(Id('unknown')),
        name: MailboxName('Unknown'),
        parentId: teamRoot.id,
        namespace: teamNamespace,
      );
      final unknownPersonalFolder = PresentationMailbox(
        MailboxId(Id('unknown-personal')),
        name: MailboxName('Unknown'),
      );

      expect(() => controller.getMailboxSubAddress(unknownTeamFolder, 'bob@example.com'), throwsA(anything));
      expect(() => controller.getMailboxSubAddress(unknownPersonalFolder, 'bob@example.com'), throwsA(anything));
    });

    test('should join server folder names from INBOX down for a personal subfolder of INBOX', () {
      final inbox = PresentationMailbox(
        MailboxId(Id('inbox')),
        name: MailboxName('INBOX'),
        role: PresentationMailbox.roleInbox,
      );
      final reports = PresentationMailbox(
        MailboxId(Id('reports')),
        name: MailboxName('Reports'),
        parentId: inbox.id,
      );
      controller.defaultMailboxTree.value =
          _buildTreeWith(MailboxNode(inbox)..addChildNode(MailboxNode(reports)));

      expect(
        controller.getMailboxSubAddress(reports, 'bob@example.com'),
        '<bob+INBOX.Reports@example.com>',
      );
    });

    test('should throw instead of building a truncated address when a personal ancestor is unknown', () {
      final orphan = PresentationMailbox(
        MailboxId(Id('orphan')),
        name: MailboxName('Reports'),
        parentId: MailboxId(Id('missing-parent')),
      );
      controller.personalMailboxTree.value = _buildTreeWith(MailboxNode(orphan));

      expect(() => controller.getMailboxSubAddress(orphan, 'bob@example.com'), throwsA(anything));
    });
  });
}

/// The same mailbox in the default tree, then in the personal tree.
(MailboxNode, MailboxNode) _putSameMailboxInTwoTrees(BaseMailboxController controller) {
  final mailboxId = MailboxId(Id('1'));
  final defaultNode = _buildNodeWithChild(mailboxId);
  final personalNode = _buildNodeWithChild(mailboxId);
  controller.defaultMailboxTree.value = _buildTreeWith(defaultNode);
  controller.personalMailboxTree.value = _buildTreeWith(personalNode);
  return (defaultNode, personalNode);
}

PresentationMailbox _namedMailbox(MailboxId id, MailboxName name) => PresentationMailbox(
  id,
  name: name,
);

MailboxNode _buildNodeWithChild(
  MailboxId id, {
  ExpandMode expandMode = ExpandMode.COLLAPSE,
}) {
  final node = MailboxNode(
    PresentationMailbox(id),
    expandMode: expandMode,
  );
  node.addChildNode(MailboxNode(
    PresentationMailbox(
      MailboxId(Id('${id.id.value}-child')),
      parentId: id,
    ),
  ));
  return node;
}

MailboxNode _namedNode(
  MailboxId id,
  MailboxName name, {
  MailboxId? parentId,
}) {
  return MailboxNode(PresentationMailbox(
    id,
    name: name,
    parentId: parentId,
  ));
}

MailboxTree _buildTreeWith(MailboxNode node) {
  final root = MailboxNode.root();
  root.addChildNode(node);
  return MailboxTree(root);
}
