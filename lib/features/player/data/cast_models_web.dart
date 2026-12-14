/// Web 端不支持局域网 SSDP / DLNA 投屏；提供同签名占位模型。
class CastDevice {
  const CastDevice({
    required this.id,
    required this.name,
    required this.address,
    this.renderer,
  });

  final String id;
  final String name;
  final String address;
  final Object? renderer;
}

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
  final int durationSeconds;
}

String buildVideoDidl({
  required String url,
  required String title,
  String? contentType,
}) => '';
