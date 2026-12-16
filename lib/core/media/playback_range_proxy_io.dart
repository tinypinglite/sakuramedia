import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:sakuramedia/core/media/playback_interleave.dart';
import 'package:sakuramedia/core/media/playback_interleave_inspector.dart';
import 'package:sakuramedia/core/media/playback_proxy_policy.dart';
import 'package:sakuramedia/core/media/playback_slice_cache.dart';
import 'package:sakuramedia/core/media/playback_upstream_lane.dart';
import 'package:sakuramedia/core/network/debug_capture_proxy.dart';
import 'package:sakuramedia/core/network/network_proxy.dart';

part 'playback_range_proxy_worker.dart';

/// Resolves a provider source URL to a loopback URL whose upstream reads follow
/// the provider's [PlaybackProxyPolicy].
abstract interface class PlaybackRangeProxy {
  Future<Uri> localUrlFor(
    String originUrl, {
    required Map<String, String> headers,
    required String cacheKey,
  });

  /// 立即取消 [cacheKey] 对应的下游会话与缓存。
  void release(String cacheKey);

  Stream<PlaybackInterleaveSignal> get interleaveSignals;

  /// 用户拖动进度条时清空运行时检测窗口，避免一次长跳转被当成异常。
  void noteUserSeek();

  Future<void> dispose();
}

/// 进程内本地 Range 切片网关（运行于独立 Worker Isolate）。
class LoopbackRangePlaybackProxy implements PlaybackRangeProxy {
  LoopbackRangePlaybackProxy._(
    this.policy,
    this._isolate,
    this._controlPort,
    this._port,
    this._responsePort,
    this._exitPort,
    this._onLog,
  ) {
    _responseSub = _responsePort.listen(_handleResponse);
    _exitSub = _exitPort.listen((_) => _handleWorkerExit());
  }

  final PlaybackProxyPolicy policy;
  final Isolate _isolate;
  final SendPort _controlPort;
  final int _port;
  final ReceivePort _responsePort;
  final ReceivePort _exitPort;
  final void Function(String message)? _onLog;
  final StreamController<PlaybackInterleaveSignal> _interleaveController =
      StreamController<PlaybackInterleaveSignal>.broadcast();
  final Completer<void> _workerExited = Completer<void>();
  late final StreamSubscription<Object?> _responseSub;
  late final StreamSubscription<Object?> _exitSub;
  Future<LoopbackRangePlaybackProxy>? _sharedFuture;
  bool _disposed = false;

  static final Map<String, Future<LoopbackRangePlaybackProxy>> _shared =
      <String, Future<LoopbackRangePlaybackProxy>>{};

  static Future<PlaybackRangeProxy> shared(PlaybackProxyPolicy policy) async {
    assert(policy.enabled);
    final existing = _shared[policy.providerKey];
    if (existing != null) {
      final proxy = await existing;
      if (!proxy._disposed) return proxy;
      if (identical(_shared[policy.providerKey], existing)) {
        _shared.remove(policy.providerKey);
      }
    }
    final created = create(policy: policy);
    _shared[policy.providerKey] = created;
    try {
      final proxy = await created;
      if (identical(_shared[policy.providerKey], created)) {
        proxy._sharedFuture = created;
      }
      return proxy;
    } catch (_) {
      if (identical(_shared[policy.providerKey], created)) {
        _shared.remove(policy.providerKey);
      }
      rethrow;
    }
  }

  static Future<LoopbackRangePlaybackProxy> create({
    required PlaybackProxyPolicy policy,
    void Function(String message)? onLog,
  }) async {
    assert(policy.enabled);
    final readyPort = ReceivePort();
    final responsePort = ReceivePort();
    final exitPort = ReceivePort();
    final isolate = await Isolate.spawn(_proxyIsolateMain, (
      readyPort.sendPort,
      responsePort.sendPort,
      policy,
      onLog != null,
      NetworkProxyRuntime.config,
    ), debugName: 'sakuramedia-playback-range-proxy');
    isolate.addOnExitListener(exitPort.sendPort);

    Object? ready;
    try {
      ready = await readyPort.first.timeout(const Duration(seconds: 10));
    } catch (_) {
      isolate.kill(priority: Isolate.immediate);
      responsePort.close();
      exitPort.close();
      rethrow;
    } finally {
      readyPort.close();
    }

    if (ready is! (SendPort, int)) {
      isolate.kill(priority: Isolate.immediate);
      responsePort.close();
      exitPort.close();
      throw StateError('playback proxy isolate failed to start: $ready');
    }
    return LoopbackRangePlaybackProxy._(
      policy,
      isolate,
      ready.$1,
      ready.$2,
      responsePort,
      exitPort,
      onLog,
    );
  }

  @override
  Stream<PlaybackInterleaveSignal> get interleaveSignals =>
      _interleaveController.stream;

  void _handleResponse(Object? message) {
    if (message is String) {
      _onLog?.call(message);
    } else if (message is PlaybackInterleaveSignal &&
        !_interleaveController.isClosed) {
      _interleaveController.add(message);
    }
  }

  void _forgetSharedInstance() {
    final entry = _sharedFuture;
    _sharedFuture = null;
    if (entry != null && identical(_shared[policy.providerKey], entry)) {
      _shared.remove(policy.providerKey);
    }
  }

  void _handleWorkerExit() {
    if (!_workerExited.isCompleted) _workerExited.complete();
    if (_disposed) return;
    _disposed = true;
    _forgetSharedInstance();
    unawaited(_responseSub.cancel());
    unawaited(_exitSub.cancel());
    _responsePort.close();
    _exitPort.close();
    if (!_interleaveController.isClosed) {
      unawaited(_interleaveController.close());
    }
  }

  @override
  Future<Uri> localUrlFor(
    String originUrl, {
    required Map<String, String> headers,
    required String cacheKey,
  }) async {
    final origin = Uri.tryParse(originUrl);
    if (origin == null) {
      throw ArgumentError.value(originUrl, 'originUrl', 'invalid URL');
    }
    if (_disposed || _workerExited.isCompleted) {
      throw StateError('playback proxy has been disposed');
    }
    final ackDone = Completer<void>();
    final ack = RawReceivePort((_) {
      if (!ackDone.isCompleted) ackDone.complete();
    });
    _controlPort.send((
      ack.sendPort,
      origin,
      Map<String, String>.of(headers),
      cacheKey,
      NetworkProxyRuntime.config,
    ));
    try {
      await Future.any<void>(<Future<void>>[
        ackDone.future,
        _workerExited.future,
      ]);
    } finally {
      ack.close();
    }
    if (_disposed || _workerExited.isCompleted) {
      throw StateError('playback proxy has been disposed');
    }
    return Uri(
      scheme: 'http',
      host: '127.0.0.1',
      port: _port,
      path: '/v',
      queryParameters: <String, String>{'k': cacheKey},
    );
  }

  @override
  void release(String cacheKey) {
    if (!_disposed) _controlPort.send(('release', cacheKey));
  }

  @override
  void noteUserSeek() {
    if (!_disposed) _controlPort.send('userSeek');
  }

  @override
  Future<void> dispose() async {
    if (_disposed) {
      await _workerExited.future.timeout(
        const Duration(seconds: 2),
        onTimeout: () {},
      );
      return;
    }
    _disposed = true;
    _forgetSharedInstance();
    try {
      _controlPort.send('dispose');
      await _workerExited.future.timeout(const Duration(seconds: 2));
    } catch (_) {
      // Worker 退出超时时下方统一清理。
    } finally {
      if (!_workerExited.isCompleted) _workerExited.complete();
      await _responseSub.cancel();
      await _exitSub.cancel();
      _responsePort.close();
      _exitPort.close();
      _isolate.kill(priority: Isolate.immediate);
      if (!_interleaveController.isClosed) {
        await _interleaveController.close();
      }
    }
  }
}

Future<void> _proxyIsolateMain(
  (SendPort, SendPort, PlaybackProxyPolicy, bool, NetworkProxyConfig?) args,
) async {
  final (readyPort, responsePort, policy, logEnabled, initialProxy) = args;
  installDebugCaptureHttpProxy();
  installNetworkProxyOverrides(initialProxy);
  final controlPort = ReceivePort();
  _LoopbackRangePlaybackProxyWorker? worker;
  var disposed = false;

  try {
    final activeWorker = await _LoopbackRangePlaybackProxyWorker.create(
      policy: policy,
      onLog: logEnabled ? responsePort.send : null,
      onInterleave: responsePort.send,
    );
    worker = activeWorker;
    readyPort.send((controlPort.sendPort, activeWorker.port));

    await for (final message in controlPort) {
      switch (message) {
        case (
          SendPort ack,
          Uri origin,
          Map<String, String> headers,
          String cacheKey,
          NetworkProxyConfig? proxyConfig,
        ):
          NetworkProxyRuntime.update(proxyConfig);
          activeWorker.registerOrigin(cacheKey, origin, headers);
          ack.send(null);
        case ('release', String cacheKey):
          activeWorker.release(cacheKey);
        case 'userSeek':
          activeWorker.noteUserSeek();
        case 'dispose':
          disposed = true;
          await activeWorker.dispose();
          controlPort.close();
          return;
      }
    }
  } catch (error) {
    readyPort.send(error.toString());
  } finally {
    controlPort.close();
    if (!disposed) await worker?.dispose();
  }
}
