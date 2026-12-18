import 'dart:async';

/// A cache box that could be neither cleared nor deleted, so its data is
/// still on disk. Names the box, which the underlying Hive error does not.
class CacheBoxClearException implements Exception {
  const CacheBoxClearException(this.boxName, this.cause);

  final String boxName;
  final Object cause;

  @override
  String toString() =>
      'CacheBoxClearException: "$boxName" left on disk: $cause';
}

/// Every cache clear that failed in one pass, where a `ParallelWaitError`
/// would report only the first.
class CacheClearException implements Exception {
  const CacheClearException(this.errors);

  final List<Object> errors;

  @override
  String toString() =>
      'CacheClearException: ${errors.length} cache(s) left on disk: ${errors.join('; ')}';
}

/// Waits for every clear, then throws a [CacheClearException] naming each one
/// that failed, where a `ParallelWaitError` would show only the first. The
/// boxes of a clear that already threw a [CacheClearException] are listed one
/// by one.
Future<void> waitForEveryClear(List<Future<void>> clears) async {
  try {
    await clears.wait;
  } on ParallelWaitError<List<void>, List<AsyncError?>> catch (error) {
    final failures = error.errors.nonNulls.toList();
    Error.throwWithStackTrace(
      CacheClearException([
        for (final failure in failures)
          if (failure.error case CacheClearException(:final errors))
            ...errors
          else
            failure.error,
      ]),
      failures.first.stackTrace,
    );
  }
}
