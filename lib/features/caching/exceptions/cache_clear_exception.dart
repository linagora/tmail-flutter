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
