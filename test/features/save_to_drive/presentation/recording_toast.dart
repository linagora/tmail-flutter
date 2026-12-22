import 'package:core/presentation/utils/app_toast.dart';
import 'package:flutter_test/flutter_test.dart';

/// Records each toast as `kind:message`.
class RecordingToast extends Fake implements AppToast {
  static const _kinds = {
    #showToastSuccessMessage: 'success',
    #showToastWarningMessage: 'warning',
    #showToastErrorMessage: 'error',
  };

  final messages = <String>[];

  // Records calls by name so the fake skips the wide AppToast signatures.
  @override
  dynamic noSuchMethod(Invocation invocation) {
    final kind = _kinds[invocation.memberName];
    if (kind == null) return super.noSuchMethod(invocation);
    messages.add('$kind:${invocation.positionalArguments[1]}');
  }
}
