import 'package:flutter/foundation.dart';
import 'package:sakuramedia/features/settings/data/download_clients_api.dart';
import 'package:sakuramedia/features/settings/data/indexer_settings_api.dart';
import 'package:sakuramedia/features/settings/data/system_diagnostics_dto.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';

/// 「两段式」诊断文案：哪坏了 / 怎么改。
///
/// **写文案的规矩**（面向自建 NAS 的普通用户，不是开发者）：
/// - 一句话说完，不加括号补丁，不解释内部机制。
/// - 只用用户看得见的名词：界面上的配置项名和服务名称。内部实现名（哨兵文件、
///   trust_env、Torznab、collection、OSError…）一律不进文案。
/// - **不猜原因**：拿不准的归因（"最常见的原因是…"）不写，宁可只说"连不上"。
/// - 后端侧自称统一用「后端」。
/// - 不写"影响"：猜不准，且用户看到红点自然知道这块不能用了。
@immutable
class DiagnosticHint {
  const DiagnosticHint({
    required this.cause,
    required this.fixHint,
    this.fixTarget,
  });

  final String cause;
  final String fixHint;
  final DiagnosticFixTarget? fixTarget;
}

const DiagnosticFixTarget _mediaLibraryTarget =
    DiagnosticFixTarget.configurationTabKey(
      'configuration-tab-media-libraries',
    );
const DiagnosticFixTarget _metadataPluginsTarget =
    DiagnosticFixTarget.configurationTabKey('configuration-tab-plugins');
const DiagnosticFixTarget _indexerTarget =
    DiagnosticFixTarget.configurationTabKey('configuration-tab-indexers');

DiagnosticHint mediaLibraryEmptyHint(AppLocalizations l10n) => DiagnosticHint(
  cause: l10n.diagnosticHintMediaLibraryEmptyCause,
  fixHint: l10n.diagnosticHintMediaLibraryEmptyFix,
  fixTarget: _mediaLibraryTarget,
);

/// 拉媒体库列表这个请求本身失败了（后端不可达、超时、5xx、或响应结构不对）。
DiagnosticHint mediaLibraryProbeFailedHint(AppLocalizations l10n) =>
    DiagnosticHint(
      cause: l10n.diagnosticHintMediaLibraryProbeFailedCause,
      fixHint: l10n.diagnosticHintBackendCheckRetryFix,
    );

DiagnosticHint metadataSourcesEmptyHint(AppLocalizations l10n) =>
    DiagnosticHint(
      cause: l10n.diagnosticHintMetadataSourcesEmptyCause,
      fixHint: l10n.diagnosticHintMetadataSourcesEmptyFix,
      fixTarget: _metadataPluginsTarget,
    );

DiagnosticHint metadataSourcesProbeFailedHint(AppLocalizations l10n) =>
    DiagnosticHint(
      cause: l10n.diagnosticHintMetadataSourcesProbeFailedCause,
      fixHint: l10n.diagnosticHintBackendCheckRetryFix,
    );

DiagnosticHint metadataSourceEmptyHint(AppLocalizations l10n) => DiagnosticHint(
  cause: l10n.diagnosticHintMetadataSourceEmptyCause,
  fixHint: l10n.diagnosticHintMetadataSourceEmptyFix,
  fixTarget: _metadataPluginsTarget,
);

DiagnosticHint metadataSourceFailedHint(AppLocalizations l10n) =>
    DiagnosticHint(
      cause: l10n.diagnosticHintMetadataSourceFailedCause,
      fixHint: l10n.diagnosticHintMetadataSourceFailedFix,
      fixTarget: _metadataPluginsTarget,
    );

DiagnosticHint metadataSourceRequestFailedHint(AppLocalizations l10n) =>
    DiagnosticHint(
      cause: l10n.diagnosticHintProbeRequestFailedCause,
      fixHint: l10n.diagnosticHintBackendCheckRetryFix,
    );

DiagnosticHint _noIndexersHint(AppLocalizations l10n) => DiagnosticHint(
  cause: l10n.diagnosticHintIndexerEmptyCause,
  fixHint: l10n.diagnosticHintIndexerEmptyFix,
  fixTarget: _indexerTarget,
);

Map<String, DiagnosticHint> indexerHints(AppLocalizations l10n) =>
    <String, DiagnosticHint>{
      'entries-empty': _noIndexersHint(l10n),
      'entry-url-invalid': DiagnosticHint(
        cause: l10n.diagnosticHintIndexerInvalidUrlCause,
        fixHint: l10n.diagnosticHintIndexerInvalidUrlFix,
        fixTarget: _indexerTarget,
      ),
      'entry-client-missing': DiagnosticHint(
        cause: l10n.diagnosticHintIndexerClientMissingCause,
        fixHint: l10n.diagnosticHintIndexerClientMissingFix,
        fixTarget: _indexerTarget,
      ),
      'entry-client-stale': DiagnosticHint(
        cause: l10n.diagnosticHintIndexerClientStaleCause,
        fixHint: l10n.diagnosticHintIndexerClientStaleFix,
        fixTarget: _indexerTarget,
      ),
      'no-indexers-configured': _noIndexersHint(l10n),
      'torznab-request-error': DiagnosticHint(
        cause: l10n.diagnosticHintIndexerTestFailedCause,
        fixHint: l10n.diagnosticHintIndexerTestFailedFix,
        fixTarget: _indexerTarget,
      ),
    };

/// 索引器静态校验结果。`null` 表示可继续执行在线连通性检测。
///
/// 规则按顺序判定，命中第一条就返回。
String? resolveIndexerConfigHintKey({
  required IndexerSettingsDto settings,
  required List<DownloadClientDto> existingClients,
}) {
  if (settings.indexers.isEmpty) return 'entries-empty';
  final existingIds = existingClients.map((c) => c.id).toSet();
  for (final entry in settings.indexers) {
    if (entry.url.trim().isEmpty || !_isHttpUrl(entry.url)) {
      return 'entry-url-invalid';
    }
    if (entry.downloadClients.isEmpty) {
      return 'entry-client-missing';
    }
    if (!entry.downloadClientIds.every(existingIds.contains)) {
      return 'entry-client-stale';
    }
  }
  return null;
}

String resolveIndexerConnectionHintKey(String? errorType) {
  switch (errorType?.trim()) {
    case 'no_indexers_configured':
      return 'no-indexers-configured';
    case 'torznab_request_error':
    default:
      return 'torznab-request-error';
  }
}

/// JoyTag 推理服务部署在后端侧，前端没有可配置入口，所以 fixTarget 一律留空。
Map<String, DiagnosticHint> joyTagHints(AppLocalizations l10n) =>
    <String, DiagnosticHint>{
      'unhealthy': DiagnosticHint(
        cause: l10n.diagnosticHintJoyTagUnhealthyCause,
        fixHint: l10n.diagnosticHintJoyTagUnhealthyFix,
      ),
      'status-unavailable': DiagnosticHint(
        cause: l10n.diagnosticHintProbeRequestFailedCause,
        fixHint: l10n.diagnosticHintBackendCheckRetryFix,
      ),
    };

bool _isHttpUrl(String value) {
  final uri = Uri.tryParse(value.trim());
  if (uri == null) return false;
  final scheme = uri.scheme.toLowerCase();
  return (scheme == 'http' || scheme == 'https') && uri.host.isNotEmpty;
}
