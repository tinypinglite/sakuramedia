import 'package:media_kit/media_kit.dart';
import 'package:sakuramedia/core/media/playback_source.dart';
import 'package:sakuramedia/core/media/playback_user_agent.dart';

const String playbackProxyVideoRole = 'v';
const String playbackProxyAudioRole = 'a';

/// 本地定长切片 Range 网关的传输与 Seek 策略。
class PlaybackProxyPolicy {
  const PlaybackProxyPolicy({
    required this.providerKey,
    required this.enabled,
    this.maxConcurrentUpstreamRequests = 2,
    this.initialSliceBytes = 2 * 1024 * 1024,
    this.maxSliceBytes = 8 * 1024 * 1024,
    this.audioSliceBytes = 2 * 1024 * 1024,
    this.cacheCapacityBytes = 32 * 1024 * 1024,
    this.gracefulDrainTimeout = const Duration(milliseconds: 80),
    this.abortCooldown = Duration.zero,
    this.requestCooldown = Duration.zero,
    this.rateLimitBackoff = Duration.zero,
    this.seekSettleInterval = Duration.zero,
    this.upstreamTimeout = const Duration(seconds: 30),
    this.downstreamFlushTimeout = const Duration(minutes: 5),
    this.retryDelay = const Duration(milliseconds: 400),
    this.maxAttempts = 3,
    this.keepAlive = true,
    this.idleConnectionTimeout = const Duration(seconds: 5),
    this.defaultUpstreamHeaders = const <String, String>{},
    this.volatileQueryKeys = const <String>{},
  }) : assert(maxConcurrentUpstreamRequests > 0),
       assert(initialSliceBytes > 0),
       assert(maxSliceBytes > 0),
       assert(audioSliceBytes > 0),
       assert(cacheCapacityBytes >= 0),
       assert(maxAttempts > 0);

  const PlaybackProxyPolicy.disabled(String providerKey)
    : this(providerKey: providerKey, enabled: false);

  final String providerKey;
  final bool enabled;
  final int maxConcurrentUpstreamRequests;
  final int initialSliceBytes;
  final int maxSliceBytes;
  final int audioSliceBytes;
  final int cacheCapacityBytes;

  /// 下游全部断开后允许在飞切片自然排空的等待预算，尽量保活 Keep-Alive 连接。
  final Duration gracefulDrainTimeout;

  /// 上游传输被强断取消后，整条 Provider 车道强制冷却的最小间隔。
  final Duration abortCooldown;
  final Duration requestCooldown;

  /// 上游明确返回并发/限流保护（如 115 `pmt` 403）时的基础退避时长。
  final Duration rateLimitBackoff;

  /// 交互式连续拖动/按键时的尾沿稳定防抖窗口。
  final Duration seekSettleInterval;

  final Duration upstreamTimeout;
  final Duration downstreamFlushTimeout;
  final Duration retryDelay;
  final int maxAttempts;
  final bool keepAlive;
  final Duration idleConnectionTimeout;
  final Map<String, String> defaultUpstreamHeaders;
  final Set<String> volatileQueryKeys;

  PlaybackProxyPolicy copyWith({
    bool? enabled,
    int? maxConcurrentUpstreamRequests,
    int? initialSliceBytes,
    int? maxSliceBytes,
    int? audioSliceBytes,
    int? cacheCapacityBytes,
    Duration? gracefulDrainTimeout,
    Duration? abortCooldown,
    Duration? requestCooldown,
    Duration? rateLimitBackoff,
    Duration? seekSettleInterval,
    Duration? upstreamTimeout,
    Duration? downstreamFlushTimeout,
    Duration? retryDelay,
    int? maxAttempts,
    bool? keepAlive,
    Duration? idleConnectionTimeout,
    Map<String, String>? defaultUpstreamHeaders,
    Set<String>? volatileQueryKeys,
  }) => PlaybackProxyPolicy(
    providerKey: providerKey,
    enabled: enabled ?? this.enabled,
    maxConcurrentUpstreamRequests:
        maxConcurrentUpstreamRequests ?? this.maxConcurrentUpstreamRequests,
    initialSliceBytes: initialSliceBytes ?? this.initialSliceBytes,
    maxSliceBytes: maxSliceBytes ?? this.maxSliceBytes,
    audioSliceBytes: audioSliceBytes ?? this.audioSliceBytes,
    cacheCapacityBytes: cacheCapacityBytes ?? this.cacheCapacityBytes,
    gracefulDrainTimeout: gracefulDrainTimeout ?? this.gracefulDrainTimeout,
    abortCooldown: abortCooldown ?? this.abortCooldown,
    requestCooldown: requestCooldown ?? this.requestCooldown,
    rateLimitBackoff: rateLimitBackoff ?? this.rateLimitBackoff,
    seekSettleInterval: seekSettleInterval ?? this.seekSettleInterval,
    upstreamTimeout: upstreamTimeout ?? this.upstreamTimeout,
    downstreamFlushTimeout:
        downstreamFlushTimeout ?? this.downstreamFlushTimeout,
    retryDelay: retryDelay ?? this.retryDelay,
    maxAttempts: maxAttempts ?? this.maxAttempts,
    keepAlive: keepAlive ?? this.keepAlive,
    idleConnectionTimeout: idleConnectionTimeout ?? this.idleConnectionTimeout,
    defaultUpstreamHeaders:
        defaultUpstreamHeaders ?? this.defaultUpstreamHeaders,
    volatileQueryKeys: volatileQueryKeys ?? this.volatileQueryKeys,
  );
}

const Set<String> _signedPlaybackVolatileQueryKeys = <String>{
  'expires',
  'signature',
  'playback_attempt_id',
  'delivery',
};

const PlaybackProxyPolicy cloud115PlaybackProxyPolicy = PlaybackProxyPolicy(
  providerKey: cloud115PlaybackProviderKey,
  enabled: true,
  // 115 直链 c=2 按文件跨节点全局计数；全局收敛为单车道串行 + 定长小切片排空保活，
  // 避免未及时回收的强断连接叠加触发风控。
  maxConcurrentUpstreamRequests: 1,
  initialSliceBytes: 1 * 1024 * 1024,
  maxSliceBytes: 4 * 1024 * 1024,
  audioSliceBytes: 1 * 1024 * 1024,
  cacheCapacityBytes: 32 * 1024 * 1024,
  gracefulDrainTimeout: Duration(milliseconds: 200),
  abortCooldown: Duration(milliseconds: 500),
  requestCooldown: Duration.zero,
  rateLimitBackoff: Duration(milliseconds: 1200),
  seekSettleInterval: Duration(milliseconds: 140),
  idleConnectionTimeout: Duration(seconds: 15),
  defaultUpstreamHeaders: <String, String>{'Referer': 'https://115.com/'},
  volatileQueryKeys: <String>{
    'expires',
    'signature',
    'sig',
    'token',
    'playback_attempt_id',
    'delivery',
    't',
    'u',
    's',
    'd',
    'c',
    'f',
    'k',
    'us',
    'uc',
    'v',
  },
);

/// 本地库由后端以 signed URL 读文件；复用同一套网关提供内存切片缓存和交错检测。
const PlaybackProxyPolicy localPlaybackProxyPolicy = PlaybackProxyPolicy(
  providerKey: localPlaybackProviderKey,
  enabled: true,
  defaultUpstreamHeaders: <String, String>{
    'User-Agent': defaultPlaybackUserAgent,
  },
  volatileQueryKeys: _signedPlaybackVolatileQueryKeys,
);

/// 光鸭播放地址先指向后端 signed URL，再由后端 302 到 CDN；复用同一套网关。
const PlaybackProxyPolicy guangyapanPlaybackProxyPolicy = PlaybackProxyPolicy(
  providerKey: guangyapanPlaybackProviderKey,
  enabled: true,
  defaultUpstreamHeaders: <String, String>{
    'User-Agent': defaultPlaybackUserAgent,
  },
  volatileQueryKeys: _signedPlaybackVolatileQueryKeys,
);

const PlaybackProxyPolicy _disabledPlaybackProxyPolicy =
    PlaybackProxyPolicy.disabled('');

PlaybackProxyPolicy playbackProxyPolicyForProvider(String? providerKey) =>
    switch (providerKey?.trim()) {
      cloud115PlaybackProviderKey => cloud115PlaybackProxyPolicy,
      localPlaybackProviderKey => localPlaybackProxyPolicy,
      guangyapanPlaybackProviderKey => guangyapanPlaybackProxyPolicy,
      _ => _disabledPlaybackProxyPolicy,
    };

String? playbackProviderKeyForMedia(Media media) {
  final explicit = playbackProviderKeyFromExtras(media.extras);
  if (explicit != null) {
    return explicit;
  }
  final userAgent = _headerValue(media.httpHeaders, 'user-agent');
  return userAgent == cloud115PlaybackUserAgent
      ? cloud115PlaybackProviderKey
      : null;
}

PlaybackProxyPolicy playbackProxyPolicyForMedia(Media media) =>
    playbackProxyPolicyForProvider(playbackProviderKeyForMedia(media));

String playbackProxyCacheKey({
  required String providerKey,
  required PlaybackProxyPolicy policy,
  required String url,
}) {
  final uri = Uri.tryParse(url);
  if (uri == null) {
    return '$providerKey:$url';
  }
  final stableQuery = <String>[];
  final queryKeys = uri.queryParametersAll.keys.toList()..sort();
  for (final key in queryKeys) {
    if (policy.volatileQueryKeys.contains(key.toLowerCase())) {
      continue;
    }
    final values = uri.queryParametersAll[key]!.toList()..sort();
    for (final value in values) {
      stableQuery.add(
        '${Uri.encodeQueryComponent(key)}=${Uri.encodeQueryComponent(value)}',
      );
    }
  }
  final suffix = stableQuery.isEmpty ? '' : '?${stableQuery.join('&')}';
  return '$providerKey:${uri.host}${uri.path}$suffix';
}

Uri playbackProxyUriWithRole(Uri localUrl, {required String role}) {
  final query = Map<String, String>.from(localUrl.queryParameters);
  query['r'] = role;
  return localUrl.replace(queryParameters: query);
}

String? _headerValue(Map<String, String>? headers, String name) {
  if (headers == null) {
    return null;
  }
  final target = name.toLowerCase();
  for (final entry in headers.entries) {
    if (entry.key.toLowerCase() == target) {
      return entry.value;
    }
  }
  return null;
}
