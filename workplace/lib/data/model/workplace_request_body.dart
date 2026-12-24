/// What a Workplace request carries.
class WorkplaceRequestBody {
  /// Called once per send, so a re-sent stream body is opened again.
  final Object? Function()? dataFactory;
  final Map<String, String> headers;
  final Map<String, dynamic> extra;

  const WorkplaceRequestBody({
    this.dataFactory,
    this.headers = const {},
    this.extra = const {},
  });
}
