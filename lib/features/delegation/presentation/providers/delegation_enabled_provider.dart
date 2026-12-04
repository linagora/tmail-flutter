import 'package:jmap_dart_client/jmap/core/session/session.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:tmail_ui_user/features/delegation/domain/extensions/session_delegation_extension.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/active_account_notifier.dart';

part 'delegation_enabled_provider.g.dart';

/// Delegation is on whenever the session supports it (ADR-0114).
bool isDelegationEnabled(Session? session) => session?.supportsDelegation == true;

@riverpod
bool delegationEnabled(Ref ref) => isDelegationEnabled(ref.watch(activeAccountProvider)?.session);
