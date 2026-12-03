import 'dart:convert';

import 'package:sakuramedia/config/app_release_channels.dart';
import 'package:sakuramedia/core/format/release_version.dart';
import 'package:sakuramedia/core/json/json_parse.dart';
import 'package:sakuramedia/core/network/api_client.dart';
import 'package:sakuramedia/features/activity/data/status_dto.dart';

class StatusApi {
  const StatusApi({required ApiClient apiClient}) : _apiClient = apiClient;

  static const _releaseCheckTimeout = Duration(seconds: 10);

  final ApiClient _apiClient;

  Future<ServerCapabilities> getCapabilities() async =>
      ServerCapabilities.fromJson(await _apiClient.get('/status/capabilities'));

  Future<StatusDto> getStatus() async {
    final response = await _apiClient.get('/status');
    return StatusDto.fromJson(response);
  }

  Future<StatusImageSearchDto> getImageSearchStatus() async {
    final response = await _apiClient.get('/status/image-search');
    return StatusImageSearchDto.fromJson(response);
  }

  Future<StatusInsightsDto> getInsights() async {
    final response = await _apiClient.get('/status/insights');
    return StatusInsightsDto.fromJson(response);
  }

  Future<StatusWatchTrendDto> getWatchTrend(WatchTrendRange range) async {
    final response = await _apiClient.get(
      '/status/watch-trend',
      queryParameters: <String, dynamic>{'range': range.apiValue},
    );
    return StatusWatchTrendDto.fromJson(response);
  }

  Future<void> resetImageSearch() => _apiClient.post('/image-search/reset');

  /// 从静态版本清单一次性检查前后端最新正式版；本地开发版本号（无法解析）
  /// 对应的通道返回 `null`，两者均不可解析时不发网络请求。
  Future<({String? frontendUpdateVersion, String? backendUpdateVersion})>
  checkAppUpdates({
    required String frontendVersion,
    required String backendVersion,
  }) async {
    final installedFrontend = ReleaseVersion.tryParse(frontendVersion);
    final installedBackend = ReleaseVersion.tryParse(backendVersion);
    if (installedFrontend == null && installedBackend == null) {
      return (frontendUpdateVersion: null, backendUpdateVersion: null);
    }
    final raw = await _apiClient.getText(
      AppReleaseChannels.releaseFeedUrl,
      requiresAuth: false,
      connectTimeout: _releaseCheckTimeout,
      receiveTimeout: _releaseCheckTimeout,
    );
    final feed = asMapOrNull(jsonDecode(raw));
    if (feed == null) {
      throw const FormatException('应用版本清单不是 JSON 对象');
    }
    return (
      frontendUpdateVersion: _resolveReleaseUpdate(
        installedFrontend,
        asMapOrNull(feed['frontend']),
      ),
      backendUpdateVersion: _resolveReleaseUpdate(
        installedBackend,
        asMapOrNull(feed['backend']),
      ),
    );
  }

  String? _resolveReleaseUpdate(
    ReleaseVersion? installedVersion,
    Map<String, dynamic>? channel,
  ) {
    if (installedVersion == null || channel == null) {
      return null;
    }
    final latestTag = asStringOrNull(channel['tag_name'], trim: true);
    final latestVersion = ReleaseVersion.tryParse(latestTag ?? '');
    if (latestVersion == null ||
        latestVersion.compareTo(installedVersion) <= 0) {
      return null;
    }
    return latestTag;
  }
}
