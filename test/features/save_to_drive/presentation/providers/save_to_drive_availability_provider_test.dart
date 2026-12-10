import 'package:core/utils/platform_info.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmap_dart_client/jmap/core/capability/default_capability.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/active_account_notifier.dart';
import 'package:tmail_ui_user/features/home/domain/extensions/session_extensions.dart';
import 'package:tmail_ui_user/features/manage_account/domain/model/preferences/delegation_config.dart';
import 'package:tmail_ui_user/features/manage_account/domain/model/preferences/preferences_setting.dart';
import 'package:tmail_ui_user/features/manage_account/domain/model/preferences/save_to_drive_config.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/save_to_drive_availability_provider.dart';
import 'package:tmail_ui_user/features/save_to_drive/presentation/providers/save_to_drive_support_notifier.dart';
import 'package:tmail_ui_user/main/providers/settings/local_settings_notifier.dart';
import 'package:tmail_ui_user/main/providers/workplace/fqdn/workplace_fqdn_provider.dart';
import 'package:workplace/data/model/workplace_enums.dart';

import '../../../../fixtures/delegation_fixtures.dart';

const _fqdn = 'workplace.example.com';
final _capability = SessionExtensions.linagoraUnauthenticatedBlobAccessCapability;

class _EnabledLocalSettingsNotifier extends LocalSettingsNotifier {
  @override
  PreferencesSetting build() => PreferencesSetting([
        SaveToDriveConfig(isEnabled: true),
        DelegationConfig(isEnabled: true),
      ]);
}

ProviderContainer _makeContainer({String? fqdn = _fqdn}) {
  final container = ProviderContainer(
    overrides: [
      workplaceFqdnProvider.overrideWith((ref) => fqdn),
      localSettingsProvider.overrideWith(_EnabledLocalSettingsNotifier.new),
    ],
  );
  addTearDown(container.dispose);

  final session = DelegationFixtures.sessionWithBobCapabilities(
    DelegationFixtures.session().accounts[DelegationFixtures.bobAccountId]!
        .accountCapabilities.keys.toSet(),
    myExtraCapabilities: {_capability},
  );
  session.capabilities[_capability] = DefaultCapability(<String, dynamic>{});
  container.read(activeAccountProvider.notifier).applySession(session);
  return container;
}

class _FqdnNotifier extends Notifier<String?> {
  @override
  String? build() => _fqdn;

  void set(String? value) => state = value;
}

typedef _Flags = ({bool gates, bool save, bool lookup, bool ui});

_Flags _flagsOf(SaveToDriveAvailability a) =>
    (gates: a.gatesHold, save: a.canSave, lookup: a.canLookup, ui: a.showsDriveUi);

const _none = (gates: false, save: false, lookup: false, ui: false);
const _all = (gates: true, save: true, lookup: true, ui: true);

void _expectEmpty(SaveToDriveAvailability availability) {
  expect(availability, SaveToDriveAvailability.empty);
  expect(_flagsOf(availability), _none);
}

void main() {
  test('a disabled preference makes availability empty', () {
    final container = _makeContainer();
    container.read(localSettingsProvider.notifier).update(PreferencesSetting.initial());

    _expectEmpty(container.read(saveToDriveAvailabilityProvider));
  });

  test('no active account makes availability empty', () {
    final container = _makeContainer();
    container.read(activeAccountProvider.notifier).clear();

    _expectEmpty(container.read(saveToDriveAvailabilityProvider));
  });

  for (final entry in {
    'missing': null,
    'empty': '',
    'unparseable': 'workplace.example.com:invalid-port',
  }.entries) {
    test('a ${entry.key} Workplace FQDN makes availability empty', () {
      final container = _makeContainer(fqdn: entry.value);

      _expectEmpty(container.read(saveToDriveAvailabilityProvider));
    });
  }

  test('an active account without the blob capability makes availability empty', () {
    final container = _makeContainer();
    container.read(activeAccountProvider.notifier).applySession(DelegationFixtures.session());

    _expectEmpty(container.read(saveToDriveAvailabilityProvider));
  });

  test('all gates allow saving and lookup', () {
    final container = _makeContainer();
    final availability = container.read(saveToDriveAvailabilityProvider);

    expect(availability.account, container.read(activeAccountProvider));
    expect(availability.platformUrl, Uri.https(_fqdn));
    expect(_flagsOf(availability), _all);
  });

  test('web makes availability empty even when every gate holds', () {
    PlatformInfo.isTestingForWeb = true;
    addTearDown(() => PlatformInfo.isTestingForWeb = false);
    final container = _makeContainer();

    _expectEmpty(container.read(saveToDriveAvailabilityProvider));
  });

  test('unsupported upload leaves lookup available', () {
    final container = _makeContainer();
    final support = container.read(saveToDriveSupportProvider.notifier);

    support.markUnsupported(WorkplaceAction.upload);
    expect(
      _flagsOf(container.read(saveToDriveAvailabilityProvider)),
      (gates: true, save: false, lookup: true, ui: true),
    );

    support.markUnsupported(WorkplaceAction.lookup);
    expect(
      _flagsOf(container.read(saveToDriveAvailabilityProvider)),
      (gates: true, save: false, lookup: false, ui: false),
    );
  });

  test('unsupported lookup leaves upload available', () {
    final container = _makeContainer();
    container.read(saveToDriveSupportProvider.notifier).markUnsupported(WorkplaceAction.lookup);

    expect(
      _flagsOf(container.read(saveToDriveAvailabilityProvider)),
      (gates: true, save: true, lookup: false, ui: true),
    );
  });

  test('switching to a delegated account requires its own blob capability', () {
    final container = _makeContainer();
    final activeAccount = container.read(activeAccountProvider.notifier);
    expect(container.read(saveToDriveAvailabilityProvider).canSave, isTrue);

    expect(activeAccount.select(DelegationFixtures.bobAccountId), isTrue);
    final delegatedAccount = container.read(activeAccountProvider)!;
    expect(delegatedAccount.isDelegated, isTrue);
    expect(delegatedAccount.session.capabilities, contains(_capability));
    _expectEmpty(container.read(saveToDriveAvailabilityProvider));

    activeAccount.selectPersonal();
    expect(container.read(saveToDriveAvailabilityProvider).canSave, isTrue);
  });

  test('marking an action twice keeps the same state', () {
    final container = _makeContainer();
    final support = container.read(saveToDriveSupportProvider.notifier);

    support.markUnsupported(WorkplaceAction.upload);
    final first = container.read(saveToDriveSupportProvider);
    support.markUnsupported(WorkplaceAction.upload);

    expect(identical(container.read(saveToDriveSupportProvider), first), isTrue);
  });

  test('a new Workplace FQDN clears the unsupported actions', () {
    final fqdn = NotifierProvider<_FqdnNotifier, String?>(_FqdnNotifier.new);
    final container = ProviderContainer(
      overrides: [workplaceFqdnProvider.overrideWith((ref) => ref.watch(fqdn))],
    );
    addTearDown(container.dispose);
    container.read(saveToDriveSupportProvider.notifier).markUnsupported(WorkplaceAction.upload);
    expect(container.read(saveToDriveSupportProvider), isNotEmpty);

    container.read(fqdn.notifier).set('other.example.com');

    expect(container.read(saveToDriveSupportProvider), isEmpty);
  });
}
