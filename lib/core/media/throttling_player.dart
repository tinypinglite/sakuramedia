import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:media_kit/media_kit.dart';
import 'package:sakuramedia/core/media/media_source_metadata.dart';
import 'package:sakuramedia/core/media/playback_interleave.dart';
import 'package:sakuramedia/core/media/playback_proxy_policy.dart';
import 'package:sakuramedia/core/media/playback_range_proxy.dart';
import 'package:sakuramedia/core/media/playback_source.dart';
import 'package:sakuramedia/core/network/debug_capture_proxy.dart';

final RegExp _mediaPlayPathPattern = RegExp(r'^/media/\d+/play(?:/.*)?$');

/// Web 端 `<video>` 无法自定义防盗链请求头，统一改走后端 `delivery=proxy`。
Media rewriteMediaForWebPlayback(Media media) {
  final uri = Uri.tryParse(media.uri);
  if (uri == null || !_mediaPlayPathPattern.hasMatch(uri.path)) {
    return media;
  }
  if (uri.queryParameters['delivery'] == 'proxy') {
    return media;
  }
  final updatedUri = uri.replace(
    queryParameters: <String, String>{
      ...uri.queryParameters,
      'delivery': 'proxy',
    },
  );
  return Media(
    updatedUri.toString(),
    extras: media.extras,
    httpHeaders: media.httpHeaders,
    start: media.start,
    end: media.end,
  );
}

Playable _rewritePlayableForWeb(Playable playable) => switch (playable) {
  Media media => rewriteMediaForWebPlayback(media),
  Playlist playlist => playlist.copyWith(
    medias: playlist.medias.map(rewriteMediaForWebPlayback).toList(),
  ),
  _ => playable,
};

/// `Player` 的薄包装，负责本地切片网关挂载、`mpv` 缓冲参数配置与交互式
/// Seek 的**尾沿稳定防抖（trailing-settle debounce）+ 在飞合并**。
class ThrottlingPlayer extends Player {
  ThrottlingPlayer({
    super.configuration,
    super.platformPlayer,
    this.playbackProxy,
  }) {
    _playlistSubscription = stream.playlist.listen(
      _handlePlaylistChanged,
      onError: (_) {},
    );
    _positionSubscription = stream.position.listen((_) {
      if (_activeSeekLoop == null &&
          _pendingSeek == null &&
          _seekSettleTimer == null) {
        _committedSeekTarget = null;
        _sinceCommittedSeek = null;
      }
    }, onError: (_) {});
  }

  /// 本地网关已接住网络切片与缓冲，关闭 libmpv 磁盘缓存并留足退避超时裕量。
  static const _proxiedPlaybackProperties = <String, String>{
    'cache-on-disk': 'no',
    'cache-secs': '20',
    'demuxer-max-bytes': '134217728',
    'demuxer-max-back-bytes': '67108864',
    'network-timeout': '20',
  };

  static const _defaultPlaybackProperties = <String, String>{
    'cache-on-disk': 'yes',
    'cache-secs': '3600000',
    'demuxer-max-bytes': '33554432',
    'demuxer-max-back-bytes': '33554432',
    'network-timeout': '5',
  };

  static const Duration _committedSeekGraceWindow = Duration(milliseconds: 250);

  Duration? _pendingSeek;
  Duration? _inFlightSeekTarget;
  Duration? _committedSeekTarget;
  Stopwatch? _sinceCommittedSeek;
  Future<void>? _activeSeekLoop;
  Timer? _seekSettleTimer;
  int _seekGeneration = 0;

  Media? _lastOpenedMedia;
  int? _lastPlaylistIndex;
  String? _lastPlaylistUri;
  bool _disposed = false;
  bool _proxiedProfileApplied = false;
  final PlaybackRangeProxy? playbackProxy;
  late final StreamSubscription<Playlist> _playlistSubscription;
  late final StreamSubscription<Duration> _positionSubscription;
  final Map<String, PlaybackRangeProxy> _activeProxies =
      <String, PlaybackRangeProxy>{};
  final Map<PlaybackRangeProxy, StreamSubscription<PlaybackInterleaveSignal>>
  _interleaveSubscriptions =
      <PlaybackRangeProxy, StreamSubscription<PlaybackInterleaveSignal>>{};
  final StreamController<PlaybackInterleaveSignal> _interleaveController =
      StreamController<PlaybackInterleaveSignal>.broadcast();

  Stream<PlaybackInterleaveSignal> get interleaveSignals =>
      _interleaveController.stream;

  Media? get _activeMedia {
    final live = state.playlist;
    if (live.index >= 0 && live.index < live.medias.length) {
      return live.medias[live.index];
    }
    // media_kit NativePlayer.open 先 stop() 清空 playlist，直到异步回调才恢复。
    return _lastOpenedMedia;
  }

  String? get activePlaybackProxyKey {
    final activeMedia = _activeMedia;
    return activeMedia == null ? null : _localRangeProxyKey(activeMedia.uri);
  }

  String resolveSplitAudioTrackUri(String fallbackOriginalUrl) {
    final activeMedia = _activeMedia;
    if (activeMedia != null) {
      final uri = Uri.tryParse(activeMedia.uri);
      if (uri != null && _isLocalRangeProxy(activeMedia.uri)) {
        return playbackProxyUriWithRole(
          uri,
          role: playbackProxyAudioRole,
        ).toString();
      }
      final originalUri = originalMediaUriFromExtras(activeMedia.extras);
      if (originalUri != null && originalUri.isNotEmpty) return originalUri;
      if (activeMedia.uri.isNotEmpty) return activeMedia.uri;
    }
    return fallbackOriginalUrl;
  }

  void _bindInterleaveSignals(PlaybackRangeProxy proxy) {
    if (_disposed || _interleaveSubscriptions.containsKey(proxy)) return;
    _interleaveSubscriptions[proxy] = proxy.interleaveSignals.listen((signal) {
      if (!_interleaveController.isClosed) _interleaveController.add(signal);
    }, onError: (_) {});
  }

  void _handlePlaylistChanged(Playlist playlist) {
    if (_disposed ||
        playlist.index < 0 ||
        playlist.index >= playlist.medias.length) {
      return;
    }
    final currentIndex = playlist.index;
    final currentUri = playlist.medias[currentIndex].uri;
    final previousUri = _lastPlaylistUri;
    final previousIndex = _lastPlaylistIndex;
    _lastPlaylistIndex = currentIndex;
    _lastPlaylistUri = currentUri;
    if (previousUri != null &&
        (previousUri != currentUri || previousIndex != currentIndex)) {
      _cancelPendingSeek();
    }
  }

  @override
  Future<void> open(Playable playable, {bool play = true}) async {
    if (_disposed) return;
    _cancelPendingSeek();
    final targetPlayable = kIsWeb ? _rewritePlayableForWeb(playable) : playable;
    _releaseUnusedProxyKeys(targetPlayable);
    final proxied = await _proxyPlayable(targetPlayable);
    if (_disposed) return;
    final hasLocalProxy = _mediasOf(
      proxied,
    ).any((media) => _isLocalRangeProxy(media.uri));
    await _configurePlaybackNetwork(hasLocalProxy: hasLocalProxy);
    if (_disposed) return;
    _lastOpenedMedia = _activeMediaFromPlayable(proxied);
    _lastPlaylistIndex = null;
    _lastPlaylistUri = null;
    await super.open(proxied, play: play);
  }

  @override
  Future<void> jump(int index) {
    _cancelPendingSeek();
    return super.jump(index);
  }

  @override
  Future<void> next() {
    _cancelPendingSeek();
    return super.next();
  }

  @override
  Future<void> previous() {
    _cancelPendingSeek();
    return super.previous();
  }

  @override
  Future<void> remove(int index) {
    _cancelPendingSeek();
    return super.remove(index);
  }

  @override
  Future<void> stop() {
    _cancelPendingSeek();
    _resetMediaTracking();
    return super.stop();
  }

  @override
  Future<void> dispose() async {
    _disposed = true;
    _cancelPendingSeek();
    _resetMediaTracking();
    await _playlistSubscription.cancel();
    await _positionSubscription.cancel();
    for (final entry in _activeProxies.entries) {
      entry.value.release(entry.key);
    }
    _activeProxies.clear();
    for (final subscription in _interleaveSubscriptions.values) {
      unawaited(subscription.cancel());
    }
    _interleaveSubscriptions.clear();
    if (!_interleaveController.isClosed) {
      await _interleaveController.close();
    }
    await super.dispose();
  }

  void _resetMediaTracking() {
    _lastOpenedMedia = null;
    _lastPlaylistIndex = null;
    _lastPlaylistUri = null;
  }

  static List<Media> _mediasOf(Playable playable) => switch (playable) {
    Media media => <Media>[media],
    Playlist playlist => playlist.medias,
    _ => const <Media>[],
  };

  void _releaseUnusedProxyKeys(Playable playable) {
    if (_activeProxies.isEmpty) return;
    final retainedKeys = <String>{};
    for (final media in _mediasOf(playable)) {
      final key = _localRangeProxyKey(media.uri);
      if (key != null) {
        retainedKeys.add(key);
        continue;
      }
      final config = _proxyConfigFor(media);
      if (config != null) {
        retainedKeys.add(
          playbackProxyCacheKey(
            providerKey: config.providerKey,
            policy: config.policy,
            url: media.uri,
          ),
        );
      }
    }
    for (final key in _activeProxies.keys.toList()) {
      if (!retainedKeys.contains(key)) {
        _activeProxies.remove(key)?.release(key);
      }
    }
  }

  static String? _localRangeProxyKey(String url) =>
      _isLocalRangeProxy(url) ? Uri.tryParse(url)?.queryParameters['k'] : null;

  Future<Playable> _proxyPlayable(Playable playable) async {
    if (kIsWeb) {
      return playable;
    }
    final medias = _mediasOf(playable);
    if (!medias.any((media) => _proxyConfigFor(media) != null)) {
      return playable;
    }

    try {
      final wrapped = <Media>[];
      for (final media in medias) {
        final config = _proxyConfigFor(media);
        if (config == null) {
          wrapped.add(media);
          continue;
        }
        final proxy =
            playbackProxy ??
            await LoopbackRangePlaybackProxy.shared(config.policy);
        if (_disposed) return playable;
        final cacheKey = playbackProxyCacheKey(
          providerKey: config.providerKey,
          policy: config.policy,
          url: media.uri,
        );
        final localUrl = await proxy.localUrlFor(
          media.uri,
          headers: media.httpHeaders ?? const <String, String>{},
          cacheKey: cacheKey,
        );
        if (_disposed) {
          proxy.release(cacheKey);
          return playable;
        }
        _bindInterleaveSignals(proxy);
        _activeProxies[cacheKey] = proxy;
        wrapped.add(
          Media(
            localUrl.toString(),
            extras: <String, dynamic>{
              ...?media.extras,
              originalMediaUriExtraKey: media.uri,
              playbackProviderKeyExtraKey: config.providerKey,
            },
            httpHeaders: media.httpHeaders,
            start: media.start,
            end: media.end,
          ),
        );
      }
      return switch (playable) {
        Playlist playlist => playlist.copyWith(medias: wrapped),
        _ => wrapped.single,
      };
    } catch (_) {
      // 本地网关异常时回退到原始地址，不阻断原本可播的视频。
      return playable;
    }
  }

  static ({String providerKey, PlaybackProxyPolicy policy})? _proxyConfigFor(
    Media media,
  ) {
    final providerKey = playbackProviderKeyForMedia(media);
    if (providerKey == null) return null;
    final policy = playbackProxyPolicyForProvider(providerKey);
    if (!policy.enabled || _isLocalRangeProxy(media.uri)) return null;
    final originalUri = Uri.tryParse(
      originalMediaUriFromExtras(media.extras) ?? media.uri,
    );
    if (originalUri?.path.toLowerCase().endsWith('.m3u8') ?? false) {
      return null;
    }
    return (providerKey: providerKey, policy: policy);
  }

  static bool _isLocalRangeProxy(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null ||
        (uri.host != '127.0.0.1' &&
            uri.host != 'localhost' &&
            uri.host != '::1')) {
      return false;
    }
    return uri.path == '/v' && uri.queryParameters.containsKey('k');
  }

  Future<void> _configurePlaybackNetwork({required bool hasLocalProxy}) async {
    final platformPlayer = platform;
    if (platformPlayer == null || _disposed) return;
    final dynamic nativePlayer = platformPlayer;
    try {
      final props = hasLocalProxy
          ? _proxiedPlaybackProperties
          : (_proxiedProfileApplied ? _defaultPlaybackProperties : null);
      if (props != null) {
        for (final entry in props.entries) {
          await nativePlayer.setProperty(entry.key, entry.value);
        }
        _proxiedProfileApplied = hasLocalProxy;
      }
      if (debugCaptureProxyActive) {
        await nativePlayer.setProperty(
          'stream-lavf-o',
          hasLocalProxy ? '' : debugCaptureStreamLavfProxyOptions,
        );
      }
    } catch (_) {
      // 网络属性调优按平台尽力而为，不阻断播放。
    }
  }

  static Media? _activeMediaFromPlayable(Playable playable) =>
      switch (playable) {
        Media media => media,
        Playlist playlist
            when playlist.index >= 0 &&
                playlist.index < playlist.medias.length =>
          playlist.medias[playlist.index],
        _ => null,
      };

  Duration get _currentSeekSettleInterval {
    final activeMedia = _activeMedia;
    return activeMedia == null
        ? Duration.zero
        : playbackProxyPolicyForMedia(activeMedia).seekSettleInterval;
  }

  /// 待执行、在飞或刚落地的最新目标位置，供相对跳转快捷键在连按时连续累加。
  Duration? get pendingSeekBasePosition {
    if (_pendingSeek != null) return _pendingSeek;
    if (_activeSeekLoop != null && _inFlightSeekTarget != null) {
      return _inFlightSeekTarget;
    }
    final committed = _committedSeekTarget;
    final sinceCommitted = _sinceCommittedSeek;
    if (committed != null &&
        sinceCommitted != null &&
        sinceCommitted.elapsed < _committedSeekGraceWindow) {
      return committed;
    }
    return null;
  }

  void _cancelPendingSeek() {
    _seekGeneration++;
    _seekSettleTimer?.cancel();
    _seekSettleTimer = null;
    _pendingSeek = null;
    _inFlightSeekTarget = null;
    _committedSeekTarget = null;
    _sinceCommittedSeek = null;
  }

  @override
  Future<void> seek(Duration duration, {bool immediate = false}) async {
    if (_disposed) return;
    final activeKey = activePlaybackProxyKey;
    if (activeKey != null) _activeProxies[activeKey]?.noteUserSeek();

    final settleInterval = immediate
        ? Duration.zero
        : _currentSeekSettleInterval;
    if (settleInterval > Duration.zero) {
      _pendingSeek = duration;
      _seekSettleTimer?.cancel();
      final generation = _seekGeneration;
      _seekSettleTimer = Timer(settleInterval, () {
        _seekSettleTimer = null;
        if (_disposed ||
            _activeSeekLoop != null ||
            generation != _seekGeneration) {
          return;
        }
        final next = _pendingSeek;
        _pendingSeek = null;
        if (next != null) {
          unawaited(
            _runSeekLoop(next).catchError((Object _) {
              // 尾沿防抖回调内部兜底，忽略销毁/切源阶段寻址异常。
            }),
          );
        }
      });
      return;
    }

    _seekSettleTimer?.cancel();
    _seekSettleTimer = null;
    final inFlight = _activeSeekLoop;
    if (inFlight != null) {
      _pendingSeek = duration;
      if (immediate) await inFlight;
      return;
    }
    _pendingSeek = null;
    await _runSeekLoop(duration);
  }

  Future<void> _runSeekLoop(Duration initialTarget) async {
    final generation = _seekGeneration;
    final completer = Completer<void>();
    final loopFuture = completer.future;
    _activeSeekLoop = loopFuture;
    try {
      Duration? target = initialTarget;
      while (target != null && !_disposed) {
        _inFlightSeekTarget = target;
        await super.seek(target);
        if (_disposed || generation != _seekGeneration) break;
        if (_seekSettleTimer == null &&
            _currentSeekSettleInterval > Duration.zero) {
          _committedSeekTarget = target;
          _sinceCommittedSeek = Stopwatch()..start();
        } else {
          _committedSeekTarget = null;
          _sinceCommittedSeek = null;
        }
        if (_seekSettleTimer != null) break;
        final next = _pendingSeek;
        _pendingSeek = null;
        target = next;
      }
    } catch (_) {
      if (generation == _seekGeneration) {
        _pendingSeek = null;
        _inFlightSeekTarget = null;
        _committedSeekTarget = null;
        _sinceCommittedSeek = null;
      }
      rethrow;
    } finally {
      _inFlightSeekTarget = null;
      if (!completer.isCompleted) completer.complete();
      if (identical(_activeSeekLoop, loopFuture)) _activeSeekLoop = null;
    }
  }
}
