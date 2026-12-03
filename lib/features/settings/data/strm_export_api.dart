import 'package:sakuramedia/core/json/json_parse.dart';
import 'package:sakuramedia/core/network/api_client.dart';
import 'package:sakuramedia/features/activity/data/activity_dto.dart';

class StrmExportApi {
  const StrmExportApi({required this.apiClient});

  final ApiClient apiClient;

  Future<StrmExportSettingsDto> getSettings() async {
    final response = await apiClient.get('/strm-export');
    return StrmExportSettingsDto.fromJson(response);
  }

  Future<StrmExportSettingsDto> updateSettings(
    Map<String, dynamic> payload,
  ) async {
    final response = await apiClient.patch('/strm-export', data: payload);
    return StrmExportSettingsDto.fromJson(response);
  }

  Future<StrmExportSettingsDto> resetSecret() async {
    final response = await apiClient.post('/strm-export/secret/reset');
    return StrmExportSettingsDto.fromJson(response);
  }
}

/// `GET /strm-export` 返回的 STRM 导出配置快照及最近一次同步记录。
class StrmExportSettingsDto {
  const StrmExportSettingsDto({
    required this.enabled,
    required this.exportRootPath,
    required this.baseUrl,
    required this.libraryIds,
    required this.exportExtrafanart,
    required this.secretRotatedAt,
    required this.cronExpr,
    required this.lastTaskRun,
  });

  final bool enabled;
  final String exportRootPath;
  final String baseUrl;
  final List<int> libraryIds;
  final bool exportExtrafanart;
  final DateTime? secretRotatedAt;
  final String cronExpr;
  final TaskRunDto? lastTaskRun;

  factory StrmExportSettingsDto.fromJson(Map<String, dynamic> json) {
    return StrmExportSettingsDto(
      enabled: asBool(json['enabled']),
      exportRootPath: asStringOrNull(json['export_root_path']) ?? '',
      baseUrl: asStringOrNull(json['base_url']) ?? '',
      libraryIds: asIntList(json['library_ids']),
      exportExtrafanart: asBool(json['export_extrafanart']),
      secretRotatedAt: asDateTime(json['secret_rotated_at']),
      cronExpr: asStringOrNull(json['cron_expr']) ?? '',
      lastTaskRun: asObjectOrNull(json['last_task_run'], TaskRunDto.fromJson),
    );
  }
}
