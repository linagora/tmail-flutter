import 'package:flutter_test/flutter_test.dart';
import 'package:tmail_ui_user/features/identity_creator/data/model/identity_cache_model.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/model/identity_action_type.dart';

void main() {
  group('IdentityCacheModel json:', () {
    test('should round-trip an unknown default choice as null', () {
      final json = IdentityCacheModel(
        identity: null,
        identityActionType: IdentityActionType.edit,
        isDefault: null,
        publicAssetsInIdentityArgumentsModel: null,
      ).toJson();

      expect(json.containsKey('isDefault'), isFalse);
      expect(IdentityCacheModel.fromJson(json).isDefault, isNull);
    });

    for (final value in [true, false]) {
      test('should round-trip a known default choice ($value)', () {
        final json = IdentityCacheModel(
          identity: null,
          identityActionType: IdentityActionType.edit,
          isDefault: value,
          publicAssetsInIdentityArgumentsModel: null,
        ).toJson();

        expect(IdentityCacheModel.fromJson(json).isDefault, value);
      });
    }

    test('should parse a legacy cache holding a bool default choice', () {
      final model = IdentityCacheModel.fromJson({
        'identityActionType': IdentityActionType.edit.name,
        'isDefault': true,
      });

      expect(model.isDefault, isTrue);
    });
  });
}
