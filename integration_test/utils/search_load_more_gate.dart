import 'package:dio/dio.dart';
import 'package:tmail_ui_user/features/thread/domain/constants/thread_constants.dart';

/// Observes pagination for one search without counting suggestions or refreshes.
class SearchLoadMoreGate extends Interceptor {
  SearchLoadMoreGate(this.keyword);

  final String keyword;
  int requests = 0;
  int dateRequests = 0;
  bool failNext = false;
  bool omitFirstEmail = false;
  String? missingId;
  RequestOptions? _firstPage;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final query = _query(options.data);
    if (query == null) return handler.next(options);

    final filter = query['filter'] as Map;
    final dateCursor = filter['before'] != null || filter['after'] != null;
    final position = query['position'] as int? ?? 0;
    if (!dateCursor && position <= 0) {
      _trackFirstPage(options, query);
      return handler.next(options);
    }

    requests++;
    if (dateCursor) dateRequests++;
    if (!failNext) return handler.next(options);

    failNext = false;
    handler.reject(DioException.badResponse(
      statusCode: 500,
      requestOptions: options,
      response: Response(requestOptions: options, statusCode: 500),
    ));
  }

  void _trackFirstPage(RequestOptions options, Map query) {
    if (omitFirstEmail && query['limit'] == ThreadConstants.maxCountEmails) {
      _firstPage ??= options;
    }
  }

  Map? _query(Object? data) {
    if (data case {'methodCalls': final List calls}) {
      return calls.whereType<List>().map(_matchingQuery).nonNulls.firstOrNull;
    }
    return null;
  }

  Map? _matchingQuery(List call) {
    if (call case ['Email/query', {'filter': {'text': final text}}, _]
        when text == keyword) {
      return call[1] as Map;
    }
    return null;
  }

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    if (identical(response.requestOptions, _firstPage)) {
      omitFirstEmail = false;
      _firstPage = null;
      _moveToNotFound(response.data['methodResponses'] as List);
    }
    handler.next(response);
  }

  void _moveToNotFound(List responses) {
    // Email/get can return rows in any order. Leave the boundary id in place
    // because the next position-based page overlaps it by one row.
    final query = responses.singleWhere((call) => call[0] == 'Email/query');
    missingId = (query[1]['ids'] as List).first as String;
    final get = responses.singleWhere((call) => call[0] == 'Email/get');
    final args = get[1] as Map;
    final emails = args['list'] as List;
    emails.removeWhere((email) => email['id'] == missingId);
    args['notFound'] = [...?args['notFound'] as List?, missingId];
  }
}
