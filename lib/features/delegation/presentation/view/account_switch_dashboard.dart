import 'package:jmap_dart_client/jmap/account_id.dart';
/// Removed once the dashboard moves to Riverpod.
abstract interface class AccountSwitchDashboard {
  bool get hasOpenComposer;

  /// Closes the composers of [endedAccountId] without saving and returns how many were open. A mobile composer route always closes.
  Future<int> closeComposers(AccountId endedAccountId);

  void resetForNewAccount();

  /// Labels of the account already selected for this switch (session setup has its own path).
  void reloadLabelSettingForShownAccount();

  /// Contact autocomplete of the account already selected for this switch.
  void setUpAutocompleteForShownAccount();
}
