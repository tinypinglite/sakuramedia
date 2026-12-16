import 'dart:async';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:sakuramedia/core/media/mp4_layout_parser.dart';
import 'package:sakuramedia/core/media/playback_interleave.dart';
import 'package:sakuramedia/core/media/playback_range_health_detector.dart';

/// 音视频交错异常旁路诊断器。
class PlaybackInterleaveInspector {
  PlaybackInterleaveInspector({
    required this.onSignal,
    required this.isKeyActive,
  });

  static const int _captureBudgetBytes = 64 * 1024 * 1024;
  static const int _captureBudgetKeys = 2;

  final void Function(PlaybackInterleaveSignal signal) onSignal;
  final bool Function(String key) isKeyActive;

  final Map<String, PlaybackRangeHealthDetector> _detectors =
      <String, PlaybackRangeHealthDetector>{};
  final Map<String, _MoovCapture> _moovCaptures = <String, _MoovCapture>{};
  final Set<String> _staticInterleaveChecked = <String>{};
  final Set<String> _staticCaptureClosed = <String>{};
  final Map<String, int> _keyGenerations = <String, int>{};
  bool _disposed = false;

  void recordVideoRange(
    String key, {
    required int? start,
    required int? end,
    required int? suffixLength,
    required int? knownTotal,
    required int maxSliceBytes,
  }) {
    if (_disposed || _staticInterleaveChecked.contains(key)) return;
    final effectiveStart =
        start ??
        (knownTotal != null && suffixLength != null
            ? math.max(0, knownTotal - suffixLength)
            : null);
    if (effectiveStart == null) return;
    final windowEnd = effectiveStart + maxSliceBytes - 1;
    // 播放器常用 `bytes=N-`；实际请求长度未知，不能用内部切片上限冒充请求大小，
    // 否则检测器的 medianLength 会被抬高。
    final effectiveEnd = start != null && end == null
        ? effectiveStart
        : end == null
        ? (knownTotal != null ? math.min(knownTotal - 1, windowEnd) : windowEnd)
        : (knownTotal != null ? math.min(end, knownTotal - 1) : end);
    if (effectiveEnd < effectiveStart) return;
    final signal = _detectors
        .putIfAbsent(key, PlaybackRangeHealthDetector.new)
        .add(
          cacheKey: key,
          start: effectiveStart,
          end: effectiveEnd,
          at: DateTime.now(),
        );
    if (signal != null) onSignal(signal);
  }

  void captureBytes(
    String key, {
    required int totalLength,
    required int offset,
    required Uint8List bytes,
  }) {
    if (_disposed ||
        bytes.isEmpty ||
        totalLength <= 0 ||
        _staticInterleaveChecked.contains(key) ||
        _staticCaptureClosed.contains(key)) {
      return;
    }
    final capture = _moovCaptures.putIfAbsent(
      key,
      () => _MoovCapture(total: totalLength),
    );
    capture.add(offset, bytes);
    if (capture.clearlyNotMp4 ?? false) {
      _moovCaptures.remove(key);
      _staticCaptureClosed.add(key);
      return;
    }
    _trimCaptureBudget(keepKey: key);
  }

  void maybeParseMoov(String key) {
    if (_disposed ||
        _staticInterleaveChecked.contains(key) ||
        _staticCaptureClosed.contains(key)) {
      return;
    }
    final capture = _moovCaptures[key];
    if (capture == null || !capture.hasNewBytes) return;
    final moov = capture.takeMoov();
    if (moov == null) return;
    // moov 提取后立即关闭捕获并释放缓冲区，静态解析期间继续保留 Range 检测，
    // 仅在解析完成确认结果后才决定是否关闭 Range 检测。
    _moovCaptures.remove(key);
    _staticCaptureClosed.add(key);
    unawaited(_parseMoov(key, moov, _keyGenerations[key] ?? 0));
  }

  void resetForSeek() {
    final now = DateTime.now();
    for (final detector in _detectors.values) {
      detector.resetForSeek(now);
    }
  }

  void release(String key) {
    _keyGenerations[key] = (_keyGenerations[key] ?? 0) + 1;
    _detectors.remove(key);
    _moovCaptures.remove(key);
    _staticInterleaveChecked.remove(key);
    _staticCaptureClosed.remove(key);
  }

  void dispose() {
    _disposed = true;
    _detectors.clear();
    _moovCaptures.clear();
    _staticInterleaveChecked.clear();
    _staticCaptureClosed.clear();
    _keyGenerations.clear();
  }

  void _trimCaptureBudget({required String keepKey}) {
    var totalAllocated = 0;
    for (final capture in _moovCaptures.values) {
      totalAllocated += capture.allocatedBytes;
    }
    if (totalAllocated <= _captureBudgetBytes &&
        _moovCaptures.length <= _captureBudgetKeys) {
      return;
    }
    for (final key in _moovCaptures.keys.toList()) {
      if (key == keepKey) continue;
      final removed = _moovCaptures.remove(key);
      if (removed != null) {
        totalAllocated -= removed.allocatedBytes;
        _staticCaptureClosed.add(key);
      }
      if (totalAllocated <= _captureBudgetBytes &&
          _moovCaptures.length <= _captureBudgetKeys) {
        break;
      }
    }
  }

  Future<void> _parseMoov(String key, Uint8List moov, int generation) async {
    Mp4InterleaveMetrics? metrics;
    try {
      metrics = await Isolate.run(() => Mp4LayoutParser.analyze(moov));
    } catch (_) {
      metrics = null;
    }
    if (_disposed ||
        !isKeyActive(key) ||
        (_keyGenerations[key] ?? 0) != generation) {
      return;
    }
    if (metrics == null) return;
    _staticInterleaveChecked.add(key);
    _detectors.remove(key);
    if (!metrics.isAbnormal) return;
    onSignal(
      PlaybackInterleaveSignal(
        cacheKey: key,
        source: PlaybackInterleaveSource.mp4Layout,
        maxDistanceBytes: metrics.maxDistanceBytes,
        spanBytes: metrics.spanP90Bytes,
        ratio: metrics.ratioP90,
      ),
    );
  }
}

class _MoovCapture {
  _MoovCapture({required this.total});

  static const int _regionCap = 32 * 1024 * 1024;
  static const Set<String> _mp4TopLevelTypes = <String>{
    'ftyp',
    'moov',
    'mdat',
    'free',
    'skip',
    'wide',
    'pnot',
    'uuid',
    'meta',
    'udta',
    'moof',
    'mfra',
    'sidx',
    'styp',
    'emsg',
    'mvex',
  };

  final int total;
  final _MoovRangeBuffer _head = _MoovRangeBuffer(
    maxBytes: _regionCap,
    keepFront: true,
  );
  final _MoovRangeBuffer _tail = _MoovRangeBuffer(
    maxBytes: _regionCap,
    keepFront: false,
  );
  int _revision = 0;
  int _scannedRevision = 0;

  bool get hasNewBytes => _revision != _scannedRevision;
  int get allocatedBytes => _head.allocatedBytes + _tail.allocatedBytes;

  bool? get clearlyNotMp4 {
    final head = _head.bytes;
    if (head == null || _head.start != 0 || head.length < 8) return null;
    final type = String.fromCharCodes(head, 4, 8);
    if (_mp4TopLevelTypes.contains(type)) return false;
    return _looksLikeKnownNonMp4(head) ? true : null;
  }

  static bool _looksLikeKnownNonMp4(Uint8List h) {
    final word = (h[0] << 24) | (h[1] << 16) | (h[2] << 8) | h[3];
    if (word == 0x1A45DFA3 || // Matroska / WebM
        word == 0x3026B275 || // ASF / WMV
        word == 0x000001BA || // MPEG-PS
        word == 0x4F676753 || // Ogg
        word == 0x52494646 || // RIFF / AVI
        (word >> 8) == 0x464C56) {
      return true; // FLV
    }
    if (h[0] == 0x47 && h.length >= 189 && h[188] == 0x47) return true;
    return h.length >= 197 && h[4] == 0x47 && h[196] == 0x47;
  }

  void add(int offset, Uint8List bytes) {
    if (bytes.isEmpty) return;
    var added = false;
    if (offset < _regionCap) {
      final take = math.min(bytes.length, _regionCap - offset);
      if (take > 0) {
        _head.add(offset, Uint8List.sublistView(bytes, 0, take));
        added = true;
      }
    }
    final from = math.max(offset, math.max(0, total - _regionCap));
    final to = math.min(offset + bytes.length, total);
    if (to > from) {
      _tail.add(from, Uint8List.sublistView(bytes, from - offset, to - offset));
      added = true;
    }
    if (added) _revision++;
  }

  Uint8List? takeMoov() {
    _scannedRevision = _revision;
    return _moovFromStart(_head) ?? _moovFromTail(_tail, total);
  }

  static int? _boxEnd(Uint8List bytes, ByteData data, int boxStart) {
    if (boxStart + 8 > bytes.length) return null;
    var size = data.getUint32(boxStart, Endian.big);
    var headerSize = 8;
    if (size == 1) {
      if (boxStart + 16 > bytes.length) return null;
      size = data.getUint64(boxStart + 8, Endian.big);
      headerSize = 16;
    } else if (size == 0) {
      size = bytes.length - boxStart;
    }
    final end = boxStart + size;
    return (size < headerSize || end > bytes.length) ? null : end;
  }

  static Uint8List? _moovFromStart(_MoovRangeBuffer buffer) {
    final bytes = buffer.bytes;
    if (bytes == null || buffer.start != 0) return null;
    final data = ByteData.sublistView(bytes);
    var position = 0;
    while (position + 8 <= bytes.length) {
      final boxEnd = _boxEnd(bytes, data, position);
      if (boxEnd == null) return null;
      if (String.fromCharCodes(bytes, position + 4, position + 8) == 'moov') {
        return Uint8List.fromList(
          Uint8List.sublistView(bytes, position, boxEnd),
        );
      }
      position = boxEnd;
    }
    return null;
  }

  static Uint8List? _moovFromTail(_MoovRangeBuffer buffer, int total) {
    final bytes = buffer.bytes;
    if (bytes == null) return null;
    final data = ByteData.sublistView(bytes);
    for (var i = 4; i + 4 <= bytes.length; i++) {
      if (bytes[i] != 0x6d ||
          bytes[i + 1] != 0x6f ||
          bytes[i + 2] != 0x6f ||
          bytes[i + 3] != 0x76) {
        continue;
      }
      final boxStart = i - 4;
      final boxEnd = _boxEnd(bytes, data, boxStart);
      if (boxEnd == null || buffer.start + boxEnd > total) continue;
      return Uint8List.fromList(Uint8List.sublistView(bytes, boxStart, boxEnd));
    }
    return null;
  }
}

class _MoovRangeBuffer {
  _MoovRangeBuffer({required this.maxBytes, required this.keepFront});

  final int maxBytes;
  final bool keepFront;
  Uint8List _data = Uint8List(0);
  int _length = 0;
  int _start = 0;

  Uint8List? get bytes =>
      _length == 0 ? null : Uint8List.sublistView(_data, 0, _length);
  int get allocatedBytes => _data.length;
  int get start => _start;

  void add(int offset, Uint8List bytes) {
    if (bytes.isEmpty) return;
    if (_length == 0) {
      _reset(offset, bytes);
      return;
    }
    final end = _start + _length;
    if (offset == end) {
      _append(bytes);
    } else if (offset < _start) {
      if (offset + bytes.length < _start) {
        _reset(offset, bytes);
        return;
      }
      final mergedStart = offset;
      final mergedEnd = math.max(end, offset + bytes.length);
      final merged = Uint8List(mergedEnd - mergedStart)
        ..setRange(0, bytes.length, bytes)
        ..setRange(
          _start - mergedStart,
          _start - mergedStart + _length,
          Uint8List.sublistView(_data, 0, _length),
        );
      _data = merged;
      _length = merged.length;
      _start = mergedStart;
      _trim();
    } else if (offset > end) {
      _reset(offset, bytes);
    } else if (offset + bytes.length > end) {
      _append(Uint8List.sublistView(bytes, end - offset));
    }
  }

  void _append(Uint8List bytes) {
    if (bytes.isEmpty) return;
    if (keepFront) {
      final take = math.min(bytes.length, maxBytes - _length);
      if (take <= 0) return;
      bytes = Uint8List.sublistView(bytes, 0, take);
    } else if (_length + bytes.length > maxBytes) {
      if (bytes.length >= maxBytes) {
        _reset(_start + _length, bytes);
        return;
      }
      final drop = _length + bytes.length - maxBytes;
      _data = Uint8List.fromList(Uint8List.sublistView(_data, drop, _length));
      _length -= drop;
      _start += drop;
    }
    final required = _length + bytes.length;
    if (_data.length < required) {
      var capacity = _data.isEmpty ? 64 * 1024 : _data.length * 2;
      if (capacity > maxBytes) capacity = maxBytes;
      if (capacity < required) capacity = required;
      _data = Uint8List(capacity)..setRange(0, _length, _data);
    }
    _data.setRange(_length, required, bytes);
    _length = required;
  }

  void _reset(int offset, Uint8List bytes) {
    _start = offset;
    _data = Uint8List.fromList(bytes);
    _length = bytes.length;
    _trim();
  }

  void _trim() {
    if (_length <= maxBytes) return;
    if (keepFront) {
      _length = maxBytes;
    } else {
      final drop = _length - maxBytes;
      _data = Uint8List.fromList(Uint8List.sublistView(_data, drop, _length));
      _length -= drop;
      _start += drop;
    }
  }
}
