import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:tmail_ui_user/features/delegation/presentation/notifier/active_account_notifier.dart';
import 'package:tmail_ui_user/features/email/presentation/model/email_loaded_cache.dart';

part 'email_loaded_cache_provider.g.dart';

/// Kept alive because the GetX email view reads it without listening.
/// Rebuilt empty when the shown account changes or a new dashboard starts, and emptied on dispose, so no body outlives its account or the session.
@Riverpod(keepAlive: true)
EmailLoadedCache emailLoadedCache(Ref ref) {
  ref.watch(activeAccountProvider.select((account) => account?.accountId));
  final cache = EmailLoadedCache();
  ref.onDispose(cache.clear);
  return cache;
}
