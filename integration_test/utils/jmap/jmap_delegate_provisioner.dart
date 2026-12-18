import 'package:delegation/model/delegate.dart';
import 'package:tmail_ui_user/features/delegation/data/network/delegate_api.dart';

import 'jmap_test_client.dart';

typedef JmapClientConnector = Future<JmapTestClient> Function();

/// Grants and revokes access to the signed-in mailbox straight through JMAP.
class JmapDelegateProvisioner {
  JmapDelegateProvisioner() : _connect = JmapTestClient.current;

  /// Acts on the mailbox of [email] instead of the signed-in one.
  JmapDelegateProvisioner.signedInAs(String email, String password)
      : _connect = (() => JmapTestClient.signedInAs(email, password));

  final JmapClientConnector _connect;

  Future<void> add(Set<String> delegateAddresses) async {
    final client = await _connect();
    final result = await DelegateApi(client.httpClient).addDelegates(client.accountId, delegateAddresses);
    if (result.rejectedUsernames.isNotEmpty) {
      throw StateError('Delegates rejected: ${result.rejectedUsernames.keys}');
    }
  }

  /// Lets [delegateAddress] send as me, or only on my behalf.
  Future<void> setSendAs(String delegateAddress, {required bool sendAs}) async {
    final client = await _connect();
    final api = DelegateApi(client.httpClient);
    await api.updateDelegateSendAs(client.accountId, await _delegate(api, client, delegateAddress), sendAs);
  }

  /// Whether [delegateAddress] may send as me, as the server stores it.
  Future<bool?> sendsAs(String delegateAddress) async {
    final client = await _connect();
    return (await _delegate(DelegateApi(client.httpClient), client, delegateAddress)).sendAs;
  }

  Future<Delegate> _delegate(DelegateApi api, JmapTestClient client, String delegateAddress) async {
    final delegates = await api.getDelegates(client.accountId);
    return delegates.where((delegate) => delegate.username == delegateAddress).firstOrNull ??
        (throw StateError('No delegate $delegateAddress'));
  }

  Future<void> removeAll() async {
    final client = await _connect();
    final api = DelegateApi(client.httpClient);
    for (final delegate in await api.getDelegates(client.accountId)) {
      await api.removeDelegate(client.accountId, delegate);
    }
  }
}
