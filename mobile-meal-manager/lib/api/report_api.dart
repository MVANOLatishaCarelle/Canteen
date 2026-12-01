import '../core/api_client.dart';
import '../core/format.dart';
import '../models/report.dart';

class ReportApi {
  ReportApi(this._client);

  final ApiClient _client;

  Future<DailyReport> daily({DateTime? on}) async {
    final json = await _client.get('/reports/daily', query: {
      'on': on != null ? toApiDate(on) : null,
    }) as Map<String, dynamic>;

    return DailyReport.fromJson(json);
  }
}
