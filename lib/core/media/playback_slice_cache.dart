import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

class RangeNotSatisfiableException implements Exception {
  const RangeNotSatisfiableException(this.total);

  final int total;
}

class ProxyTimeoutException implements Exception {
  const ProxyTimeoutException(this.message);

  final String message;
}

class SliceCancelledException implements Exception {
  const SliceCancelledException();
}

class UpstreamRateLimitedException implements Exception {
  const UpstreamRateLimitedException();
}

class CachedMediaSlice {
  const CachedMediaSlice({
    required this.key,
    required this.start,
    required this.bytes,
  });

  final String key;
  final int start;
  final Uint8List bytes;

  int get length => bytes.length;
  int get end => start + bytes.length - 1;
}

/// Worker Isolate 内的全局定长切片 LRU 缓存。
class MediaSliceCache {
  MediaSliceCache({required this.capacityBytes});

  final int capacityBytes;
  final List<CachedMediaSlice> _entries = <CachedMediaSlice>[];
  int _totalBytes = 0;

  CachedMediaSlice? findCovering(String key, int offset) {
    var bestIndex = -1;
    var bestEnd = -1;
    for (var i = 0; i < _entries.length; i++) {
      final entry = _entries[i];
      if (entry.key == key &&
          offset >= entry.start &&
          offset <= entry.end &&
          entry.end > bestEnd) {
        bestEnd = entry.end;
        bestIndex = i;
      }
    }
    if (bestIndex < 0) return null;
    final matched = _entries.removeAt(bestIndex);
    _entries.add(matched);
    return matched;
  }

  int? nextCachedStartAfter(String key, int offset) {
    int? nearest;
    for (final entry in _entries) {
      if (entry.key == key &&
          entry.start > offset &&
          (nearest == null || entry.start < nearest)) {
        nearest = entry.start;
      }
    }
    return nearest;
  }

  void put(String key, int start, Uint8List bytes) {
    if (bytes.isEmpty || capacityBytes <= 0 || bytes.length > capacityBytes) {
      return;
    }
    final end = start + bytes.length - 1;
    _entries.removeWhere((entry) {
      final covered =
          entry.key == key && entry.start >= start && entry.end <= end;
      if (covered) _totalBytes -= entry.length;
      return covered;
    });
    _entries.add(CachedMediaSlice(key: key, start: start, bytes: bytes));
    _totalBytes += bytes.length;
    while (_totalBytes > capacityBytes && _entries.isNotEmpty) {
      _totalBytes -= _entries.removeAt(0).length;
    }
  }

  void removeKey(String key) {
    _entries.removeWhere((entry) {
      final match = entry.key == key;
      if (match) _totalBytes -= entry.length;
      return match;
    });
  }

  void clear() {
    _entries.clear();
    _totalBytes = 0;
  }
}

/// 正在排队或下载中的上游定长切片。
///
/// 采用单缓冲渐进式分叉（Progressive Tee）：上游每写入一段字节立即唤醒
/// 等待该区间的本地读取者，兼顾首包零等待与同区段音视频并发合并。
class InFlightSlice {
  InFlightSlice({
    required this.key,
    required this.role,
    required this.start,
    required this.requestedEnd,
    this.cacheable = true,
  }) {
    _progressClock.start();
    _lastProgressUs = _progressClock.elapsedMicroseconds;
  }

  final String key;
  final String role;
  final int start;
  final int requestedEnd;
  final bool cacheable;

  final Stopwatch _progressClock = Stopwatch();
  final Completer<void> _headersCompleter = Completer<void>();
  Completer<void> _progressCompleter = Completer<void>();

  int _lastProgressUs = 0;
  Uint8List? _buffer;

  bool headersResolved = false;
  int actualEnd = -1;
  int totalLength = 0;
  String? contentType;
  int received = 0;
  bool isDone = false;
  Object? error;
  int activeConsumers = 0;

  void Function()? onZeroConsumers;
  void Function()? onConsumerAttached;

  int get effectiveEnd => headersResolved ? actualEnd : requestedEnd;
  int get idleMicroseconds =>
      _progressClock.elapsedMicroseconds - _lastProgressUs;

  void touchProgress() {
    _lastProgressUs = _progressClock.elapsedMicroseconds;
  }

  void Function() attach() {
    activeConsumers++;
    onConsumerAttached?.call();
    var detached = false;
    return () {
      if (detached) return;
      detached = true;
      if (activeConsumers > 0) activeConsumers--;
      if (activeConsumers == 0 && !isDone) onZeroConsumers?.call();
    };
  }

  void resolveHeaders({
    required int actualEnd,
    required int totalLength,
    String? contentType,
  }) {
    if (headersResolved || isDone) return;
    final expected = actualEnd - start + 1;
    if (expected <= 0) {
      fail(const SliceCancelledException());
      return;
    }
    this.actualEnd = actualEnd;
    this.totalLength = totalLength;
    this.contentType = contentType;
    _buffer = Uint8List(expected);
    headersResolved = true;
    touchProgress();
    if (!_headersCompleter.isCompleted) _headersCompleter.complete();
  }

  void appendChunk(List<int> chunk) {
    final buffer = _buffer;
    if (buffer == null || isDone || chunk.isEmpty) return;
    final remaining = buffer.length - received;
    if (remaining <= 0) return;
    final take = math.min(remaining, chunk.length);
    buffer.setRange(received, received + take, chunk);
    received += take;
    touchProgress();
    _notifyProgress();
  }

  void completeBody() => _finish();

  void fail(Object err) => _finish(err);

  void _finish([Object? err]) {
    if (isDone) return;
    error ??= err;
    isDone = true;
    if (err == null) touchProgress();
    if (!_headersCompleter.isCompleted) _headersCompleter.complete();
    _notifyProgress();
  }

  Uint8List takeCompletedBuffer() {
    final buffer = _buffer;
    if (buffer == null || !isDone || error != null) {
      throw StateError('slice is not completed');
    }
    return buffer;
  }

  Future<void> waitForHeaders(Completer<void> cancel) async {
    if (cancel.isCompleted) throw const SliceCancelledException();
    if (!headersResolved && !isDone && error == null) {
      await Future.any<void>(<Future<void>>[
        _headersCompleter.future,
        cancel.future,
      ]);
    }
    if (cancel.isCompleted) throw const SliceCancelledException();
    if (error != null) throw error!;
    if (!headersResolved) throw const SliceCancelledException();
  }

  Future<Uint8List?> readChunkAt(
    int fileOffset, {
    required int maxEnd,
    required Completer<void> cancel,
  }) async {
    if (cancel.isCompleted) throw const SliceCancelledException();
    final localStart = fileOffset - start;
    final localLimit = math.min(maxEnd, actualEnd) - start + 1;
    if (localStart < 0 || localStart >= localLimit) return null;
    while (received <= localStart && !isDone) {
      await Future.any<void>(<Future<void>>[
        _progressCompleter.future,
        cancel.future,
      ]);
      if (cancel.isCompleted) throw const SliceCancelledException();
    }
    if (received > localStart) {
      return Uint8List.sublistView(
        _buffer!,
        localStart,
        math.min(received, localLimit),
      );
    }
    if (error != null) throw error!;
    return null;
  }

  void _notifyProgress() {
    final current = _progressCompleter;
    _progressCompleter = Completer<void>();
    if (!current.isCompleted) current.complete();
  }
}
