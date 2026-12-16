import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:sakuramedia/core/media/playback_proxy_policy.dart';
import 'package:sakuramedia/core/media/playback_slice_cache.dart';

part 'playback_upstream_transfer.dart';

/// Provider 全局上游单车道（或有界并发车道）调度器。
///
/// 所有媒体共享固定的 [_LaneSlot] 池，切集、重试与 `localUrlFor` 重载均无法
/// 绕过槽位上限或强断冷却；正常收完切片时复用 Keep-Alive 连接。
class ProviderUpstreamLane {
  ProviderUpstreamLane({
    required this.policy,
    required this.cache,
    this.onLog,
    this.onVideoSliceBytes,
    this.onVideoSliceCompleted,
  }) : _slots = List<_LaneSlot>.generate(
         policy.maxConcurrentUpstreamRequests,
         (_) => _LaneSlot(policy),
       );

  final PlaybackProxyPolicy policy;
  final MediaSliceCache cache;
  final void Function(String message)? onLog;
  final void Function(String key, int totalLength, int offset, Uint8List bytes)?
  onVideoSliceBytes;
  final void Function(String key)? onVideoSliceCompleted;

  final Stopwatch _clock = Stopwatch()..start();
  final Map<String, _MediaOrigin> _origins = <String, _MediaOrigin>{};
  final List<_LaneSlot> _slots;
  final Queue<InFlightSlice> _queue = Queue<InFlightSlice>();
  final List<InFlightSlice> _inFlightSlices = <InFlightSlice>[];

  Timer? _pumpTimer;
  int? _scheduledWakeUs;
  bool _disposed = false;

  bool hasOrigin(String key) => _origins.containsKey(key);
  int? knownTotalLength(String key) => _origins[key]?.totalLength;
  String? contentTypeFor(String key) => _origins[key]?.contentType;

  void registerOrigin(String key, Uri originUrl, Map<String, String> headers) {
    final existing = _origins[key];
    if (existing != null) {
      existing.headers = headers;
      if (existing.originUrl != originUrl) {
        existing.originUrl = originUrl;
        // 新的 playback_attempt_id 需要走一次后端 302 以确认直连模式，
        // 但保留 totalLength、内存切片缓存以及车道连接/冷却状态。
        existing.resolvedUrl = null;
      }
      return;
    }
    _origins[key] = _MediaOrigin(originUrl: originUrl, headers: headers);
  }

  void unregisterOrigin(String key) {
    _origins.remove(key);
    cache.removeKey(key);
    _pruneQueue(cancelKey: key);
  }

  Future<({int totalLength, String? contentType})> ensureMetadata({
    required String key,
    required Completer<void> cancel,
  }) async {
    final origin = _origins[key];
    if (origin == null) throw const SliceCancelledException();
    final cachedTotal = origin.totalLength;
    if (cachedTotal != null && cachedTotal > 0) {
      return (totalLength: cachedTotal, contentType: origin.contentType);
    }
    final (slice, detach) = acquireSlice(
      key: key,
      role: '',
      start: 0,
      end: 0,
      cacheable: false,
    );
    try {
      await slice.waitForHeaders(cancel);
      return (totalLength: slice.totalLength, contentType: slice.contentType);
    } finally {
      detach();
    }
  }

  (InFlightSlice, void Function()) acquireSlice({
    required String key,
    required String role,
    required int start,
    required int end,
    bool cacheable = true,
  }) {
    for (final existing in _inFlightSlices) {
      if (existing.key == key &&
          !existing.isDone &&
          existing.error == null &&
          (existing.cacheable || !cacheable) &&
          start >= existing.start &&
          start <= existing.effectiveEnd) {
        return (existing, existing.attach());
      }
    }

    final slice = InFlightSlice(
      key: key,
      role: role,
      start: start,
      requestedEnd: end,
      cacheable: cacheable,
    );
    slice.onZeroConsumers = () {
      if (!_disposed && !slice.isDone) scheduleMicrotask(_pumpQueue);
    };
    _inFlightSlices.add(slice);
    // 先 attach 再进队和 pump，避免 _pruneQueue 把刚创建的切片误判为孤立任务。
    final detach = slice.attach();
    _queue.add(slice);
    _pumpQueue();
    return (slice, detach);
  }

  void _pruneQueue({String? cancelKey}) {
    _queue.removeWhere((slice) {
      final drop =
          (cancelKey != null && slice.key == cancelKey) ||
          slice.activeConsumers == 0;
      if (drop) {
        _inFlightSlices.remove(slice);
        slice.fail(const SliceCancelledException());
      }
      return drop;
    });
  }

  void _pumpQueue() {
    if (_disposed) return;
    _pruneQueue();
    if (_queue.isEmpty) return;

    final nowUs = _clock.elapsedMicroseconds;
    int? earliestWakeUs;

    for (final slot in _slots) {
      if (_queue.isEmpty) break;
      if (slot.busy) continue;
      if (slot.cooldownUntilUs > nowUs) {
        earliestWakeUs = earliestWakeUs == null
            ? slot.cooldownUntilUs
            : math.min(earliestWakeUs, slot.cooldownUntilUs);
        continue;
      }
      final slice = _queue.removeFirst();
      slot.busy = true;
      unawaited(_runSlice(slot, slice));
    }

    if (_queue.isNotEmpty) {
      final waitingKeys = <String>{for (final slice in _queue) slice.key};
      for (final slot in _slots) {
        final active = slot.activeTransfer;
        if (!slot.busy || active == null || active.cancelled) continue;
        if (!waitingKeys.any((k) => k != active.slice.key)) continue;
        final thresholdUs = active.slice.headersResolved
            ? math.max(policy.gracefulDrainTimeout.inMicroseconds, 250000)
            : math.min(policy.upstreamTimeout.inMicroseconds, 800000);
        final idleUs = active.slice.idleMicroseconds;
        if (idleUs >= thresholdUs) {
          active.abort(
            const ProxyTimeoutException('upstream stalled while waiting'),
          );
        } else {
          final wakeAt = nowUs + (thresholdUs - idleUs);
          earliestWakeUs = earliestWakeUs == null
              ? wakeAt
              : math.min(earliestWakeUs, wakeAt);
        }
      }
    }

    if (earliestWakeUs != null) _schedulePumpAt(earliestWakeUs);
  }

  void _schedulePumpAt(int targetUs) {
    if (_disposed) return;
    final existingWake = _scheduledWakeUs;
    if (_pumpTimer != null &&
        existingWake != null &&
        existingWake <= targetUs) {
      return;
    }
    _pumpTimer?.cancel();
    _scheduledWakeUs = targetUs;
    final delayUs = math.max(0, targetUs - _clock.elapsedMicroseconds);
    _pumpTimer = Timer(Duration(microseconds: delayUs), () {
      _pumpTimer = null;
      _scheduledWakeUs = null;
      _pumpQueue();
    });
  }

  Future<void> _runSlice(_LaneSlot slot, InFlightSlice slice) async {
    final origin = _origins[slice.key];
    if (_disposed || origin == null || slice.activeConsumers == 0) {
      _inFlightSlices.remove(slice);
      slice.fail(const SliceCancelledException());
      slot.busy = false;
      _pumpQueue();
      return;
    }

    slice.touchProgress();
    final transfer = _Transfer(slice: slice, slot: slot, origin: origin);
    slot.activeTransfer = transfer;

    void scheduleGracefulDrain() {
      if (transfer.cancelled || transfer.finished || slice.isDone) return;
      if (!slice.headersResolved ||
          policy.gracefulDrainTimeout <= Duration.zero) {
        transfer.abort(const SliceCancelledException());
        return;
      }
      transfer.drainTimer ??= Timer(policy.gracefulDrainTimeout, () {
        transfer.drainTimer = null;
        if (slice.activeConsumers == 0 && !slice.isDone) {
          transfer.abort(const SliceCancelledException());
        }
      });
    }

    slice.onConsumerAttached = transfer.cancelDrainTimer;
    slice.onZeroConsumers = scheduleGracefulDrain;
    if (slice.activeConsumers == 0) scheduleGracefulDrain();

    try {
      final opened = await _openWithRetry(transfer);
      if (opened == null) {
        throw const HttpException('upstream range request failed');
      }
      final total = origin.totalLength!;
      slice.resolveHeaders(
        actualEnd: opened.actualEnd,
        totalLength: total,
        contentType: origin.contentType,
      );
      if (slice.activeConsumers == 0) scheduleGracefulDrain();

      await _pumpBody(
        transfer,
        opened.response,
        expected: opened.actualEnd - slice.start + 1,
        totalLength: total,
      );

      if (slice.cacheable &&
          !transfer.cancelled &&
          slice.error == null &&
          _origins.containsKey(slice.key)) {
        cache.put(slice.key, slice.start, slice.takeCompletedBuffer());
        if (slice.role == playbackProxyVideoRole) {
          onVideoSliceCompleted?.call(slice.key);
        }
      }
    } catch (error) {
      slice.fail(error);
    } finally {
      slice.onZeroConsumers = null;
      slice.onConsumerAttached = null;
      transfer.finish();
      _inFlightSlices.remove(slice);
      slot.activeTransfer = null;
      if (transfer.socketBroken) {
        if (!transfer.clientReset) slot.resetClient();
        if (policy.abortCooldown > Duration.zero) {
          slot.cooldownUntilUs =
              _clock.elapsedMicroseconds + policy.abortCooldown.inMicroseconds;
        }
      } else if (policy.requestCooldown > Duration.zero) {
        slot.cooldownUntilUs =
            _clock.elapsedMicroseconds + policy.requestCooldown.inMicroseconds;
      }
      slot.busy = false;
      _pumpQueue();
    }
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _pumpTimer?.cancel();
    _pumpTimer = null;
    while (_queue.isNotEmpty) {
      _queue.removeFirst().fail(const SliceCancelledException());
    }
    for (final slice in _inFlightSlices.toList()) {
      slice.fail(const SliceCancelledException());
    }
    _inFlightSlices.clear();
    for (final slot in _slots) {
      slot.activeTransfer?.abort(const SliceCancelledException());
      slot.close();
    }
    _origins.clear();
    cache.clear();
  }
}
