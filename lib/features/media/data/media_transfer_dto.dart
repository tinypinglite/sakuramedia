import 'package:sakuramedia/core/json/json_parse.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';

class MediaTransferLibraryDto {
  const MediaTransferLibraryDto({required this.id, required this.name});

  final int id;
  final String name;

  factory MediaTransferLibraryDto.fromJson(Map<String, dynamic> json) {
    return MediaTransferLibraryDto(
      id: asInt(json['id']),
      name: asStringOrNull(json['name'], trim: true) ?? '',
    );
  }
}

class MediaTransferCandidatesDto {
  const MediaTransferCandidatesDto({
    required this.sourceLibrary,
    required this.targets,
  });

  final MediaTransferLibraryDto sourceLibrary;
  final List<MediaTransferLibraryDto> targets;

  factory MediaTransferCandidatesDto.fromJson(Map<String, dynamic> json) {
    final source = asMapOrNull(json['source_library']);
    if (source == null) {
      throw const FormatException('media_transfer.source_library is required');
    }
    return MediaTransferCandidatesDto(
      sourceLibrary: MediaTransferLibraryDto.fromJson(source),
      targets: asObjectList(json['targets'], MediaTransferLibraryDto.fromJson),
    );
  }
}

class MediaTransferAcceptedResponseDto {
  const MediaTransferAcceptedResponseDto({
    required this.taskRunId,
    required this.taskKey,
    required this.state,
  });

  final int taskRunId;
  final String taskKey;
  final String state;

  factory MediaTransferAcceptedResponseDto.fromJson(Map<String, dynamic> json) {
    return MediaTransferAcceptedResponseDto(
      taskRunId: asInt(json['task_run_id']),
      taskKey: asStringOrNull(json['task_key'], trim: true) ?? '',
      state: asStringOrNull(json['state'], trim: true) ?? '',
    );
  }
}

enum MediaTransferFileStatus {
  pending,
  transferred,
  skipped,
  failed,
  cleanupIncomplete,
  unexecuted;

  static MediaTransferFileStatus fromWire(String? value) {
    return switch (value) {
      'transferred' => MediaTransferFileStatus.transferred,
      'skipped' => MediaTransferFileStatus.skipped,
      'failed' => MediaTransferFileStatus.failed,
      'cleanup_incomplete' => MediaTransferFileStatus.cleanupIncomplete,
      'unexecuted' => MediaTransferFileStatus.unexecuted,
      _ => MediaTransferFileStatus.pending,
    };
  }

  bool get isTransferred => this == MediaTransferFileStatus.transferred;
}

/// `GET /media-transfers/{task_run_id}/files` 的单文件迁移结果。
class MediaTransferFileDto {
  const MediaTransferFileDto({
    required this.mediaId,
    required this.fileName,
    required this.movieNumber,
    required this.sizeBytes,
    required this.status,
    required this.reasonCode,
    required this.targetCommitted,
  });

  final int mediaId;
  final String fileName;
  final String? movieNumber;
  final int sizeBytes;
  final MediaTransferFileStatus status;
  final String? reasonCode;
  final bool targetCommitted;

  factory MediaTransferFileDto.fromJson(Map<String, dynamic> json) {
    return MediaTransferFileDto(
      mediaId: asInt(json['media_id']),
      fileName: json['file_name'] as String? ?? '',
      movieNumber: asStringOrNull(json['movie_number'], trim: true),
      sizeBytes: asInt(json['size_bytes']),
      status: MediaTransferFileStatus.fromWire(json['status'] as String?),
      reasonCode: asStringOrNull(json['reason_code'], trim: true),
      targetCommitted: json['target_committed'] == true,
    );
  }
}

/// 媒体迁移失败原因（`files[].reason_code`）到当前语言短文案的映射。
///
/// 只覆盖当前迁移流程会写入的原因；未知取值回退原值，空值回退通用未知文案。
String describeMediaTransferReason(String code, AppLocalizations l10n) {
  return switch (code) {
    'media_busy' => l10n.mediaTransferReasonMediaBusy,
    'library_changed' => l10n.mediaTransferReasonLibraryChanged,
    'media_unavailable' => l10n.mediaTransferReasonMediaUnavailable,
    'source_changed' => l10n.mediaTransferReasonSourceChanged,
    'stage_failed' => l10n.mediaTransferReasonStageFailed,
    'switch_failed' => l10n.mediaTransferReasonSwitchFailed,
    'target_verification_failed' =>
      l10n.mediaTransferReasonTargetVerificationFailed,
    'source_cleanup_failed' => l10n.mediaTransferReasonSourceCleanupFailed,
    'cleanup_unconfirmed' => l10n.mediaTransferReasonCleanupUnconfirmed,
    'interrupted' => l10n.mediaTransferReasonInterrupted,
    'transfer_setup_failed' => l10n.mediaTransferReasonTransferSetupFailed,
    'target_not_available' => l10n.mediaTransferReasonTargetNotAvailable,
    'source_missing_sha1' => l10n.mediaTransferReasonSourceMissingSha1,
    'source_missing_md5' => l10n.mediaTransferReasonSourceMissingMd5,
    _ => code.isEmpty ? l10n.mediaTransferReasonUnknown : code,
  };
}
