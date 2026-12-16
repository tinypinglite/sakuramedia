part of 'playback_range_proxy_io.dart';

class _LoopbackRangePlaybackProxyWorker {
  static const int _downstreamFlushBytes = 256 * 1024;
  static const Duration _downstreamFlushInterval = Duration(milliseconds: 16);

  _LoopbackRangePlaybackProxyWorker._(
    this.policy,
    this._server,
    this._onLog,
    void Function(PlaybackInterleaveSignal signal) onInterleave,
  ) : _cache = MediaSliceCache(capacityBytes: policy.cacheCapacityBytes) {
    _inspector = PlaybackInterleaveInspector(
      onSignal: onInterleave,
      isKeyActive: (key) => _lane.hasOrigin(key),
    );
    _lane = ProviderUpstreamLane(
      policy: policy,
      cache: _cache,
      onLog: _onLog,
      onVideoSliceBytes: (key, totalLength, offset, bytes) =>
          _inspector.captureBytes(
            key,
            totalLength: totalLength,
            offset: offset,
            bytes: bytes,
          ),
      onVideoSliceCompleted: _inspector.maybeParseMoov,
    );
  }

  final PlaybackProxyPolicy policy;
  final HttpServer _server;
  final void Function(String message)? _onLog;
  final MediaSliceCache _cache;
  late final ProviderUpstreamLane _lane;
  late final PlaybackInterleaveInspector _inspector;
  final Set<_DownstreamReader> _readers = <_DownstreamReader>{};
  bool _disposed = false;

  int get port => _server.port;

  static Future<_LoopbackRangePlaybackProxyWorker> create({
    required PlaybackProxyPolicy policy,
    void Function(String message)? onLog,
    required void Function(PlaybackInterleaveSignal signal) onInterleave,
  }) async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final worker = _LoopbackRangePlaybackProxyWorker._(
      policy,
      server,
      onLog,
      onInterleave,
    );
    server.listen(worker._handle);
    return worker;
  }

  void registerOrigin(
    String cacheKey,
    Uri origin,
    Map<String, String> headers,
  ) {
    _cancelReaders(cacheKey);
    _lane.registerOrigin(cacheKey, origin, <String, String>{
      ...policy.defaultUpstreamHeaders,
      ...headers,
    });
  }

  void release(String cacheKey) {
    _cancelReaders(cacheKey);
    _lane.unregisterOrigin(cacheKey);
    _inspector.release(cacheKey);
  }

  void noteUserSeek() => _inspector.resetForSeek();

  void _cancelReaders(String key, {String? role}) {
    for (final reader in _readers.toList()) {
      if (reader.key == key && (role == null || reader.role == role)) {
        reader.cancel();
      }
    }
  }

  Future<void> _handle(HttpRequest request) async {
    final response = request.response;
    final key = request.uri.queryParameters['k'];
    if (key == null || !_lane.hasOrigin(key)) {
      response.statusCode = HttpStatus.notFound;
      await _closeQuietly(response);
      return;
    }

    final rawRange = request.headers.value(HttpHeaders.rangeHeader);
    final range = rawRange == null ? null : _tryParseRange(rawRange);
    if (rawRange != null && range == null) {
      response.statusCode = HttpStatus.badRequest;
      await _closeQuietly(response);
      return;
    }

    final role = request.uri.queryParameters['r'] == playbackProxyAudioRole
        ? playbackProxyAudioRole
        : playbackProxyVideoRole;
    _cancelReaders(key, role: role);

    if (role == playbackProxyVideoRole &&
        range != null &&
        request.method != 'HEAD') {
      _inspector.recordVideoRange(
        key,
        start: range.start,
        end: range.end,
        suffixLength: range.suffixLength,
        knownTotal: _lane.knownTotalLength(key),
        maxSliceBytes: policy.maxSliceBytes,
      );
    }

    final stopwatch = Stopwatch()..start();
    final reader = _DownstreamReader(key, role);
    _readers.add(reader);
    try {
      response.bufferOutput = false;
      _onLog?.call(
        '▶ ${request.method} key=$key role=$role range=${rawRange ?? '(none)'}',
      );
      await _serveRequest(reader, response, range, request.method);
      if (reader.cancelled) {
        await _sendError(response, reader, HttpStatus.serviceUnavailable);
      } else {
        await response.close();
      }
      _onLog?.call(
        '■ key=$key role=$role range=${rawRange ?? '(none)'} '
        'in ${stopwatch.elapsedMilliseconds}ms',
      );
    } on RangeNotSatisfiableException catch (error) {
      await _sendError(
        response,
        reader,
        HttpStatus.requestedRangeNotSatisfiable,
        contentRange: 'bytes */${error.total}',
      );
    } on UpstreamRateLimitedException {
      await _sendError(
        response,
        reader,
        HttpStatus.serviceUnavailable,
        logMessage: '✗ key=$key upstream rate limited',
      );
    } on ProxyTimeoutException catch (error) {
      await _sendError(
        response,
        reader,
        HttpStatus.gatewayTimeout,
        logMessage: '✗ key=$key timeout: ${error.message}',
      );
    } on SliceCancelledException {
      await _sendError(response, reader, HttpStatus.serviceUnavailable);
    } catch (error) {
      await _sendError(
        response,
        reader,
        HttpStatus.badGateway,
        logMessage: '✗ key=$key ${error.runtimeType}',
      );
    } finally {
      reader.cancel();
      _readers.remove(reader);
      if (role == playbackProxyVideoRole) _inspector.maybeParseMoov(key);
    }
  }

  static (int start, int end) _resolveBounds(
    int total, {
    int? start,
    int? end,
    int? suffixLength,
  }) {
    final s =
        start ?? (suffixLength != null ? math.max(0, total - suffixLength) : 0);
    final e = end == null ? total - 1 : math.min(end, total - 1);
    if (s >= total || s > e) throw RangeNotSatisfiableException(total);
    return (s, e);
  }

  Future<void> _serveRequest(
    _DownstreamReader reader,
    HttpResponse response,
    ({int? start, int? end, int? suffixLength})? range,
    String method,
  ) async {
    if (method == 'HEAD') {
      final meta = await _lane.ensureMetadata(
        key: reader.key,
        cancel: reader.cancelToken,
      );
      final (start, end) = _resolveBounds(
        meta.totalLength,
        start: range?.start,
        end: range?.end,
        suffixLength: range?.suffixLength,
      );
      _setHeaders(
        response,
        start: start,
        end: end,
        total: meta.totalLength,
        partial: range != null,
        contentType: meta.contentType,
      );
      reader.responseStarted = true;
      return;
    }

    if (range != null && range.start == null) {
      final meta = await _lane.ensureMetadata(
        key: reader.key,
        cancel: reader.cancelToken,
      );
      final (start, end) = _resolveBounds(
        meta.totalLength,
        suffixLength: range.suffixLength,
      );
      await _streamSlices(
        reader,
        response,
        start: start,
        requestedEnd: end,
        partial: true,
      );
      return;
    }

    final start = range?.start ?? 0;
    final requestedEnd = range?.end;
    final knownTotal = _lane.knownTotalLength(reader.key);
    if (knownTotal != null && knownTotal > 0) {
      _resolveBounds(knownTotal, start: start, end: requestedEnd);
    }

    await _streamSlices(
      reader,
      response,
      start: start,
      requestedEnd: requestedEnd,
      partial: range != null,
    );
  }

  Future<void> _streamSlices(
    _DownstreamReader reader,
    HttpResponse response, {
    required int start,
    required int? requestedEnd,
    required bool partial,
  }) async {
    var cursor = start;
    int? total = _lane.knownTotalLength(reader.key);
    int? effectiveEnd = (total != null && total > 0)
        ? _resolveBounds(total, start: start, end: requestedEnd).$2
        : null;
    String? resolvedContentType = _lane.contentTypeFor(reader.key);
    var videoSliceBytes = math.min(
      policy.initialSliceBytes,
      policy.maxSliceBytes,
    );
    final flushStopwatch = Stopwatch()..start();
    var bytesSinceFlush = 0;

    Future<void> flushIfNeeded({bool force = false}) async {
      if (reader.cancelled) throw const SliceCancelledException();
      if (bytesSinceFlush == 0 && !force) return;
      if (force ||
          bytesSinceFlush >= _downstreamFlushBytes ||
          flushStopwatch.elapsed >= _downstreamFlushInterval) {
        try {
          await response.flush().timeout(policy.downstreamFlushTimeout);
          bytesSinceFlush = 0;
          flushStopwatch.reset();
        } catch (_) {
          reader.cancel();
          throw const SliceCancelledException();
        }
      }
    }

    int resolveTotalBounds(int resolvedTotal, String? contentType) {
      if (contentType != null) resolvedContentType ??= contentType;
      if (effectiveEnd != null) return effectiveEnd!;
      final (_, end) = _resolveBounds(
        resolvedTotal,
        start: start,
        end: requestedEnd,
      );
      total = resolvedTotal;
      effectiveEnd = end;
      return end;
    }

    Future<void> emitChunk(Uint8List bytes, {int? offsetForCapture}) async {
      if (bytes.isEmpty) return;
      if (offsetForCapture != null && reader.role == playbackProxyVideoRole) {
        _inspector.captureBytes(
          reader.key,
          totalLength: total!,
          offset: offsetForCapture,
          bytes: bytes,
        );
      }
      final firstChunk = !reader.responseStarted;
      if (firstChunk) {
        _setHeaders(
          response,
          start: start,
          end: effectiveEnd!,
          total: total!,
          partial: partial,
          contentType: resolvedContentType ?? _lane.contentTypeFor(reader.key),
        );
        reader.responseStarted = true;
      }
      try {
        response.add(bytes);
      } catch (_) {
        reader.cancel();
        throw const SliceCancelledException();
      }
      bytesSinceFlush += bytes.length;
      await flushIfNeeded(force: firstChunk);
    }

    while (!reader.cancelled &&
        (effectiveEnd == null || cursor <= effectiveEnd!)) {
      final cached = _cache.findCovering(reader.key, cursor);
      final cachedTotal = total ?? _lane.knownTotalLength(reader.key);
      if (cached != null && cachedTotal != null && cachedTotal > 0) {
        final targetEnd = resolveTotalBounds(cachedTotal, null);
        final maxEnd = math.min(cached.end, targetEnd);
        if (cursor <= maxEnd) {
          var offset = cursor - cached.start;
          final sliceEnd = maxEnd - cached.start + 1;
          while (offset < sliceEnd && !reader.cancelled) {
            final chunkEnd = math.min(offset + _downstreamFlushBytes, sliceEnd);
            await emitChunk(
              Uint8List.sublistView(cached.bytes, offset, chunkEnd),
              offsetForCapture: cached.start + offset,
            );
            cursor += chunkEnd - offset;
            offset = chunkEnd;
          }
          continue;
        }
      }

      final targetSize = reader.role == playbackProxyAudioRole
          ? policy.audioSliceBytes
          : videoSliceBytes;
      var desiredEnd = cursor + targetSize - 1;
      if (effectiveEnd != null) {
        desiredEnd = math.min(desiredEnd, effectiveEnd!);
      } else if (requestedEnd != null) {
        desiredEnd = math.min(desiredEnd, requestedEnd);
      }
      if (cachedTotal != null && cachedTotal > 0) {
        desiredEnd = math.min(desiredEnd, cachedTotal - 1);
      }
      final nextCachedStart = _cache.nextCachedStartAfter(reader.key, cursor);
      if (nextCachedStart != null) {
        desiredEnd = math.min(desiredEnd, nextCachedStart - 1);
      }
      if (desiredEnd < cursor) desiredEnd = cursor;

      final (slice, detach) = _lane.acquireSlice(
        key: reader.key,
        role: reader.role,
        start: cursor,
        end: desiredEnd,
      );
      try {
        await slice.waitForHeaders(reader.cancelToken);
        final targetEnd = resolveTotalBounds(
          slice.totalLength,
          slice.contentType,
        );
        final sliceTargetEnd = math.min(slice.actualEnd, targetEnd);
        if (sliceTargetEnd < cursor) continue;
        while (cursor <= sliceTargetEnd && !reader.cancelled) {
          final chunk = await slice.readChunkAt(
            cursor,
            maxEnd: sliceTargetEnd,
            cancel: reader.cancelToken,
          );
          if (chunk == null) break;
          await emitChunk(chunk);
          cursor += chunk.length;
        }
      } finally {
        detach();
      }

      if (reader.role == playbackProxyVideoRole) {
        videoSliceBytes = math.min(videoSliceBytes * 2, policy.maxSliceBytes);
      }
    }

    if (!reader.cancelled) await flushIfNeeded(force: true);
  }

  void _setHeaders(
    HttpResponse response, {
    required int start,
    required int end,
    required int total,
    required bool partial,
    required String? contentType,
  }) {
    response.statusCode = partial ? HttpStatus.partialContent : HttpStatus.ok;
    response.headers.set(HttpHeaders.acceptRangesHeader, 'bytes');
    response.headers.set(
      HttpHeaders.contentTypeHeader,
      contentType ?? 'video/mp4',
    );
    response.headers.contentLength = end - start + 1;
    if (partial) {
      response.headers.set(
        HttpHeaders.contentRangeHeader,
        'bytes $start-$end/$total',
      );
    }
  }

  Future<void> _sendError(
    HttpResponse response,
    _DownstreamReader reader,
    int statusCode, {
    String? contentRange,
    String? logMessage,
  }) async {
    final effectiveStatus = reader.cancelled
        ? HttpStatus.serviceUnavailable
        : statusCode;
    if (!reader.responseStarted) {
      try {
        response.headers.clear();
        response.statusCode = effectiveStatus;
        if (!reader.cancelled && contentRange != null) {
          response.headers.set(HttpHeaders.contentRangeHeader, contentRange);
        }
        response.headers.contentLength = 0;
      } catch (_) {
        // 响应头可能已发出或连接已断开。
      }
    }
    if (!reader.cancelled && logMessage != null) _onLog?.call(logMessage);
    await _closeQuietly(response);
  }

  Future<void> _closeQuietly(HttpResponse response) async {
    try {
      await response.close();
    } catch (_) {
      // 下游连接可能已断开，忽略关闭异常。
    }
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    for (final reader in _readers.toList()) {
      reader.cancel();
    }
    _readers.clear();
    _lane.dispose();
    _inspector.dispose();
    try {
      await _server.close(force: true);
    } catch (_) {
      // 释放阶段允许 server 已提前关闭。
    }
  }
}

class _DownstreamReader {
  _DownstreamReader(this.key, this.role);

  final String key;
  final String role;
  final Completer<void> cancelToken = Completer<void>();
  bool responseStarted = false;

  bool get cancelled => cancelToken.isCompleted;
  void cancel() {
    if (!cancelToken.isCompleted) cancelToken.complete();
  }
}

({int? start, int? end, int? suffixLength})? _tryParseRange(String value) {
  final match = RegExp(r'^bytes=(\d*)-(\d*)$').firstMatch(value.trim());
  if (match == null) return null;
  final startText = match.group(1)!;
  final endText = match.group(2)!;
  if (startText.isEmpty && endText.isEmpty) return null;
  if (startText.isEmpty) {
    final suffix = int.tryParse(endText);
    return (suffix == null || suffix <= 0)
        ? null
        : (start: null, end: null, suffixLength: suffix);
  }
  final start = int.tryParse(startText);
  final end = endText.isEmpty ? null : int.tryParse(endText);
  if (start == null || (end != null && end < start)) return null;
  return (start: start, end: end, suffixLength: null);
}
