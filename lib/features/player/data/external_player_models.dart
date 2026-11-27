import 'package:flutter/foundation.dart';

/// 外部播放器的单媒体传输方式；默认保留后端返回的地址。
enum ExternalPlaybackMode {
  followBackend,
  proxy,
  redirect;

  static final RegExp _mediaPlayPathPattern = RegExp(
    r'/media/[0-9]+/play(?:/|$)',
  );

  String applyToUrl(String url) {
    if (this == followBackend) return url;
    final uri = Uri.tryParse(url);
    // 合并播放、切片及非媒体网关地址使用各自的传输契约。
    if (uri == null ||
        !_mediaPlayPathPattern.hasMatch(uri.path) ||
        !uri.queryParameters.containsKey('signature') ||
        !uri.queryParameters.containsKey('expires')) {
      return url;
    }
    return uri
        .replace(
          queryParameters: {
            ...uri.queryParametersAll,
            'delivery': [name],
          },
        )
        .toString();
  }
}

/// 系统中可处理“播放视频”的外部播放器条目。
class ExternalPlayerApp {
  const ExternalPlayerApp({required this.id, required this.label});

  /// 平台提供的播放器唯一标识（Android 为包名，macOS / Windows 为应用路径）。
  final String id;

  /// 用户可读的应用名称（来自系统）。
  final String label;

  static ExternalPlayerApp? fromMap(Map<Object?, Object?> map) {
    final id = map['id'];
    if (id is! String || id.isEmpty) {
      return null;
    }
    final label = map['label'];
    return ExternalPlayerApp(
      id: id,
      label: label is String && label.isNotEmpty ? label : id,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ExternalPlayerApp && other.id == id && other.label == label;

  @override
  int get hashCode => Object.hash(id, label);
}

/// 「默认外部播放器」偏好的值对象。
///
/// 未选择任何外部播放器（[hasExternalPlayer] 为 false）时表示使用应用内
/// 播放器。持久化读写在 `externalPlayerPreferenceProvider`。
@immutable
class ExternalPlayerSelection {
  const ExternalPlayerSelection({
    this.playerId,
    this.label,
    this.playbackMode = ExternalPlaybackMode.followBackend,
  });

  /// 选定播放器的平台标识；为空表示使用应用内播放器。
  final String? playerId;

  /// 选定播放器的显示名称。
  final String? label;

  final ExternalPlaybackMode playbackMode;

  bool get hasExternalPlayer => playerId != null && playerId!.isNotEmpty;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ExternalPlayerSelection &&
        other.playerId == playerId &&
        other.label == label &&
        other.playbackMode == playbackMode;
  }

  @override
  int get hashCode => Object.hash(playerId, label, playbackMode);
}
