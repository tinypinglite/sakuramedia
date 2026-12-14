import 'package:upnp_client/upnp_client.dart';

/// 局域网内可投屏的 DLNA 媒体渲染设备（电视 / 投屏盒子）。
class CastDevice {
  const CastDevice({
    required this.id,
    required this.name,
    required this.address,
    required this.renderer,
  });

  /// 设备稳定标识（优先 UDN，缺失时退化为定位地址）。
  final String id;

  /// 设备显示名（friendlyName）。
  final String name;

  /// 设备主机地址，用于界面展示。
  final String address;

  /// upnp_client 的媒体渲染器句柄，用于下发播放指令。
  final MediaRenderer renderer;
}

/// 一次进行中的投屏会话：目标设备 + 正在投送的媒体信息。
class CastSession {
  const CastSession({
    required this.device,
    required this.mediaId,
    required this.movieNumber,
    required this.durationSeconds,
  });

  final CastDevice device;
  final int mediaId;
  final String movieNumber;

  /// 影片本地数据里的时长；电视上报不可靠时用作兜底。
  final int durationSeconds;
}

/// 生成 DLNA 播放用的视频 DIDL-Lite 元数据。
///
/// upnp_client 自带的 DIDL 构建只覆盖音频场景，投屏需要
/// `object.item.videoItem`，因此按 UPnP 元数据规范拼装最小可用结构。
/// 设备不校验元数据时可以省略，但部分电视会因此拒绝播放。
String buildVideoDidl({
  required String url,
  required String title,
  String? contentType,
}) {
  final resourceType = contentType == null || contentType.isEmpty
      ? 'video/mp4'
      : contentType;
  final trimmedTitle = title.trim();
  final displayTitle = trimmedTitle.isEmpty ? url : trimmedTitle;
  return '<DIDL-Lite'
      ' xmlns="urn:schemas-upnp-org:metadata-1-0/DIDL-Lite/"'
      ' xmlns:dc="http://purl.org/dc/elements/1.1/"'
      ' xmlns:upnp="urn:schemas-upnp-org:metadata-1-0/upnp/">'
      '<item id="0" parentID="-1" restricted="1">'
      '<dc:title>${_escapeXml(displayTitle)}</dc:title>'
      '<upnp:class>object.item.videoItem</upnp:class>'
      '<res protocolInfo="http-get:*:$resourceType:*">'
      '${_escapeXml(url)}'
      '</res>'
      '</item>'
      '</DIDL-Lite>';
}

String _escapeXml(String value) {
  return value
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;')
      .replaceAll("'", '&apos;');
}
