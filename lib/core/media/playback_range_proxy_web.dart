import 'dart:async';

import 'package:sakuramedia/core/media/playback_interleave.dart';
import 'package:sakuramedia/core/media/playback_proxy_policy.dart';

/// Web 端没有进程内 loopback 代理，浏览器 `<video>` 原生支持 HTTP Range。
abstract interface class PlaybackRangeProxy {
  Future<Uri> localUrlFor(
    String originUrl, {
    required Map<String, String> headers,
    required String cacheKey,
  });

  void release(String cacheKey);

  Stream<PlaybackInterleaveSignal> get interleaveSignals;

  void noteUserSeek();

  Future<void> dispose();
}

class LoopbackRangePlaybackProxy implements PlaybackRangeProxy {
  const LoopbackRangePlaybackProxy._();

  static Future<PlaybackRangeProxy> shared(PlaybackProxyPolicy policy) {
    return Future<PlaybackRangeProxy>.error(
      UnsupportedError('LoopbackRangePlaybackProxy is unavailable on web.'),
    );
  }

  static Future<LoopbackRangePlaybackProxy> create({
    required PlaybackProxyPolicy policy,
    void Function(String message)? onLog,
  }) {
    return Future<LoopbackRangePlaybackProxy>.error(
      UnsupportedError('LoopbackRangePlaybackProxy is unavailable on web.'),
    );
  }

  @override
  Future<Uri> localUrlFor(
    String originUrl, {
    required Map<String, String> headers,
    required String cacheKey,
  }) async => Uri.parse(originUrl);

  @override
  void release(String cacheKey) {}

  @override
  Stream<PlaybackInterleaveSignal> get interleaveSignals =>
      const Stream<PlaybackInterleaveSignal>.empty();

  @override
  void noteUserSeek() {}

  @override
  Future<void> dispose() async {}
}
