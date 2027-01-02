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

/// STRM 导出时目录内 NFO 文件的命名策略。
enum StrmExportNfoNaming {
  movieNfo('movie_nfo'),
  sameAsStrm('same_as_strm'),
  both('both');

  const StrmExportNfoNaming(this.apiValue);

  final String apiValue;

  static StrmExportNfoNaming fromApiValue(String? value) {
    for (final item in values) {
      if (item.apiValue == value) return item;
    }
    return StrmExportNfoNaming.movieNfo;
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
    this.nfoNaming = StrmExportNfoNaming.movieNfo,
    required this.secretRotatedAt,
    required this.cronExpr,
    required this.lastTaskRun,
  });

  final bool enabled;
  final String exportRootPath;
  final String baseUrl;
  final List<int> libraryIds;
  final bool exportExtrafanart;

  /// 为 `null` 表示后端尚未提供 `nfo_naming` 字段，前端隐藏该选项且不在 PATCH 中提交。
  final StrmExportNfoNaming? nfoNaming;
  final DateTime? secretRotatedAt;
  final String cronExpr;
  final TaskRunDto? lastTaskRun;

  factory StrmExportSettingsDto.fromJson(Map<String, dynamic> json) {
    final rawNfoNaming = asStringOrNull(json['nfo_naming']);
    return StrmExportSettingsDto(
      enabled: asBool(json['enabled']),
      exportRootPath: asStringOrNull(json['export_root_path']) ?? '',
      baseUrl: asStringOrNull(json['base_url']) ?? '',
      libraryIds: asIntList(json['library_ids']),
      exportExtrafanart: asBool(json['export_extrafanart']),
      nfoNaming: rawNfoNaming == null
          ? null
          : StrmExportNfoNaming.fromApiValue(rawNfoNaming),
      secretRotatedAt: asDateTime(json['secret_rotated_at']),
      cronExpr: asStringOrNull(json['cron_expr']) ?? '',
      lastTaskRun: asObjectOrNull(json['last_task_run'], TaskRunDto.fromJson),
    );
  }
}
