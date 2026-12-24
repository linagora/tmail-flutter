/// What a Workplace request targets on the stack.
class WorkplaceRequestRoute {
  final String method;
  final List<String> pathSegments;
  final Map<String, String> queryParameters;

  /// Whether a `403` here refuses the token itself. Elsewhere it is a real
  /// permission denial.
  final bool forbiddenMeansStaleToken;

  const WorkplaceRequestRoute({
    required this.method,
    required this.pathSegments,
    this.queryParameters = const {},
    this.forbiddenMeansStaleToken = false,
  });
}
