part of 'playback_upstream_lane.dart';

extension _ProviderUpstreamTransfer on ProviderUpstreamLane {
  Future<void> _pumpBody(
    _Transfer transfer,
    HttpClientResponse upstream, {
    required int expected,
    required int totalLength,
  }) async {
    final slice = transfer.slice;

    Future<void> readStream() async {
      try {
        final timed = upstream.timeout(
          policy.upstreamTimeout,
          onTimeout: (sink) {
            sink.addError(
              const ProxyTimeoutException('upstream response body timed out'),
            );
            sink.close();
          },
        );
        await for (final chunk in timed) {
          if (transfer.cancelled || slice.isDone) break;
          slice.touchProgress();
          final remaining = expected - slice.received;
          if (remaining <= 0) {
            // 吞掉多余字节让响应正常结束，保活 Keep-Alive 连接。
            continue;
          }
          final take = math.min(remaining, chunk.length);
          final bytes = take == chunk.length
              ? (chunk is Uint8List ? chunk : Uint8List.fromList(chunk))
              : Uint8List.fromList(chunk.sublist(0, take));
          final offset = slice.start + slice.received;
          slice.appendChunk(bytes);
          if (slice.role == playbackProxyVideoRole) {
            onVideoSliceBytes?.call(slice.key, totalLength, offset, bytes);
          }
        }
        transfer.socketInFlight = false;
        if (!transfer.cancelled && slice.error == null) {
          if (slice.received < expected) {
            transfer.socketBroken = true;
            slice.fail(const HttpException('upstream range ended early'));
          } else {
            slice.completeBody();
          }
        }
      } on ProxyTimeoutException catch (error) {
        if (!transfer.cancelled) transfer.abort(error);
        transfer.socketInFlight = false;
      } catch (error) {
        transfer.socketInFlight = false;
        if (!transfer.cancelled) {
          transfer.socketBroken = true;
          slice.fail(error);
        }
      }
    }

    await Future.any<void>(<Future<void>>[
      readStream(),
      transfer.aborted.future,
    ]);
  }

  void _checkCircuitBreaker(_MediaOrigin origin) {
    final untilUs = origin.rateLimitedUntilUs;
    if (untilUs == null) return;
    if (_clock.elapsedMicroseconds < untilUs) {
      throw const UpstreamRateLimitedException();
    }
    origin.rateLimitedUntilUs = null;
    origin.consecutiveRateLimitHits = 0;
  }

  Duration _recordRateLimitHit(_MediaOrigin origin, int attempt) {
    final hits = ++origin.consecutiveRateLimitHits;
    onLog?.call('⏳ 115 rate limit (hit $hits/${policy.maxAttempts})');
    if (hits >= policy.maxAttempts) {
      origin.consecutiveRateLimitHits = 0;
      origin.rateLimitBackoffUntilUs = null;
      if (policy.rateLimitBackoff > Duration.zero) {
        origin.rateLimitedUntilUs =
            _clock.elapsedMicroseconds +
            (policy.rateLimitBackoff * 4).inMicroseconds;
      }
      throw const UpstreamRateLimitedException();
    }
    final delay = policy.rateLimitBackoff > Duration.zero
        ? policy.rateLimitBackoff * hits
        : policy.retryDelay;
    if (delay > Duration.zero) {
      origin.rateLimitBackoffUntilUs =
          _clock.elapsedMicroseconds + delay.inMicroseconds;
    }
    if (attempt >= policy.maxAttempts) {
      throw const UpstreamRateLimitedException();
    }
    return delay;
  }

  Future<({HttpClientResponse response, int actualEnd})?> _openWithRetry(
    _Transfer transfer,
  ) async {
    final origin = transfer.origin;
    final slot = transfer.slot;
    final start = transfer.slice.start;
    final end = transfer.slice.requestedEnd;
    _checkCircuitBreaker(origin);

    for (var attempt = 1; attempt <= policy.maxAttempts; attempt++) {
      transfer.throwIfCancelled();
      final backoffUntilUs = origin.rateLimitBackoffUntilUs;
      if (backoffUntilUs != null) {
        final remainingUs = backoffUntilUs - _clock.elapsedMicroseconds;
        if (remainingUs > 0) {
          await _sleep(transfer, Duration(microseconds: remainingUs));
          transfer.throwIfCancelled();
        }
      }
      _checkCircuitBreaker(origin);

      Future<bool> resetAndRetry({bool clearResolved = false}) async {
        if (clearResolved) origin.resolvedUrl = null;
        slot.resetClient();
        transfer.socketInFlight = false;
        if (attempt >= policy.maxAttempts) return false;
        await _sleep(transfer, policy.retryDelay);
        return true;
      }

      try {
        final response = await _openWithRedirects(transfer);
        transfer.throwIfCancelled();
        final status = response.statusCode;

        if (status == HttpStatus.forbidden) {
          final snippet = await _drainResponse(
            transfer,
            response,
            collect: true,
          );
          transfer.throwIfCancelled();
          if (_isCloud115RateLimitBody(snippet)) {
            await _sleep(transfer, _recordRateLimitHit(origin, attempt));
            transfer.throwIfCancelled();
            continue;
          }
          if (await resetAndRetry(clearResolved: true)) continue;
          return null;
        }

        if ((status == HttpStatus.gone ||
                status == HttpStatus.tooManyRequests ||
                status >= 500) &&
            attempt < policy.maxAttempts) {
          await _drainResponse(transfer, response);
          transfer.throwIfCancelled();
          await resetAndRetry(clearResolved: true);
          continue;
        }

        if (status == HttpStatus.requestedRangeNotSatisfiable) {
          final match = RegExp(r'^bytes\s+\*/(\d+)$').firstMatch(
            response.headers.value(HttpHeaders.contentRangeHeader) ?? '',
          );
          final total = match == null ? null : int.tryParse(match.group(1)!);
          await _drainResponse(transfer, response);
          transfer.throwIfCancelled();
          if (total != null && total > 0) {
            origin.totalLength = total;
            throw RangeNotSatisfiableException(total);
          }
          slot.resetClient();
          return null;
        }

        if (status != HttpStatus.partialContent) {
          // 非 206（例如上游忽略 Range 返回 200 整文件）直接重置连接，避免 drain 整包。
          slot.resetClient();
          transfer.socketInFlight = false;
          return null;
        }

        final range = _parseContentRange(response);
        final total = range?.total;
        if (range == null ||
            range.start != start ||
            total == null ||
            total <= 0 ||
            (origin.totalLength != null && origin.totalLength != total) ||
            math.min(range.end, end) < start) {
          if (range != null && range.start == start) {
            await _drainResponse(transfer, response);
          } else {
            slot.resetClient();
            transfer.socketInFlight = false;
          }
          return null;
        }

        transfer.throwIfCancelled();
        origin.totalLength = total;
        origin.clearRateLimitState();
        final contentType = response.headers.contentType?.toString();
        if (contentType != null) origin.contentType ??= contentType;
        onLog?.call('↑ slice $start-${range.end}');
        return (response: response, actualEnd: math.min(range.end, end));
      } on SliceCancelledException {
        rethrow;
      } on RangeNotSatisfiableException {
        rethrow;
      } on UpstreamRateLimitedException {
        rethrow;
      } on ProxyTimeoutException {
        transfer.throwIfCancelled();
        if (await resetAndRetry()) continue;
        transfer.socketBroken = true;
        rethrow;
      } catch (error) {
        transfer.throwIfCancelled();
        onLog?.call('✗ open range $start-$end failed: ${error.runtimeType}');
        if (await resetAndRetry()) continue;
        return null;
      }
    }
    return null;
  }

  Future<HttpClientResponse> _openWithRedirects(_Transfer transfer) async {
    final origin = transfer.origin;
    final slot = transfer.slot;
    var url = origin.resolvedUrl ?? origin.originUrl;
    for (var redirect = 0; redirect <= 5; redirect++) {
      if (transfer.cancelled || _disposed) {
        throw const SliceCancelledException();
      }
      transfer.socketInFlight = true;
      final request = await slot.client.getUrl(url);
      transfer.activeRequest = request;
      if (transfer.cancelled || _disposed) {
        request.abort();
        transfer.activeRequest = null;
        transfer.socketInFlight = false;
        throw const SliceCancelledException();
      }
      request
        ..followRedirects = false
        ..persistentConnection = policy.keepAlive;
      request.headers.set(HttpHeaders.acceptEncodingHeader, 'identity');
      origin.headers.forEach(request.headers.set);
      request.headers.set(
        HttpHeaders.rangeHeader,
        'bytes=${transfer.slice.start}-${transfer.slice.requestedEnd}',
      );

      final response = await request.close().timeout(
        policy.upstreamTimeout,
        onTimeout: () {
          request.abort();
          throw const ProxyTimeoutException(
            'upstream response headers timed out',
          );
        },
      );
      transfer.activeRequest = null;
      if (transfer.cancelled || _disposed) {
        transfer.socketBroken = true;
        if (!transfer.clientReset) slot.resetClient();
        transfer.socketInFlight = false;
        throw const SliceCancelledException();
      }
      final code = response.statusCode;
      if (code != HttpStatus.movedPermanently &&
          code != HttpStatus.found &&
          code != HttpStatus.seeOther &&
          code != HttpStatus.temporaryRedirect &&
          code != HttpStatus.permanentRedirect) {
        origin.resolvedUrl = url;
        return response;
      }
      final location = response.headers.value(HttpHeaders.locationHeader);
      await _drainResponse(transfer, response, rethrowOnError: true);
      transfer.throwIfCancelled();
      if (location == null || location.isEmpty) {
        throw const HttpException('redirect without Location');
      }
      url = url.resolve(location);
    }
    throw const HttpException('too many redirects');
  }

  Future<void> _sleep(_Transfer transfer, Duration delay) async {
    if (delay <= Duration.zero || transfer.cancelled || _disposed) return;
    final done = Completer<void>();
    final timer = Timer(delay, () {
      if (!done.isCompleted) done.complete();
    });
    try {
      await Future.any<void>(<Future<void>>[
        done.future,
        transfer.aborted.future,
      ]);
    } finally {
      timer.cancel();
    }
  }

  Future<String> _drainResponse(
    _Transfer transfer,
    HttpClientResponse response, {
    bool collect = false,
    bool rethrowOnError = false,
  }) async {
    final collected = collect ? BytesBuilder(copy: false) : null;
    try {
      await for (final chunk in response.timeout(policy.upstreamTimeout)) {
        if (collected != null && collected.length < 512) {
          final remaining = 512 - collected.length;
          collected.add(
            chunk.length <= remaining ? chunk : chunk.sublist(0, remaining),
          );
        }
      }
    } catch (error) {
      if (!transfer.cancelled) transfer.slot.resetClient();
      if (rethrowOnError) {
        if (error is TimeoutException) {
          throw const ProxyTimeoutException(
            'redirect response drain timed out',
          );
        }
        rethrow;
      }
    } finally {
      transfer.socketInFlight = false;
    }
    return collected == null
        ? ''
        : utf8.decode(collected.takeBytes(), allowMalformed: true);
  }
}

bool _isCloud115RateLimitBody(String body) =>
    body.toLowerCase().contains('115 pmt');

({int start, int end, int? total})? _parseContentRange(
  HttpClientResponse response,
) {
  final value = response.headers.value(HttpHeaders.contentRangeHeader);
  final match = RegExp(
    r'^bytes\s+(\d+)-(\d+)/(\d+|\*)$',
  ).firstMatch(value ?? '');
  if (match == null) return null;
  final start = int.tryParse(match.group(1)!);
  final end = int.tryParse(match.group(2)!);
  final totalText = match.group(3)!;
  final total = totalText == '*' ? null : int.tryParse(totalText);
  if (start == null || end == null || end < start) return null;
  return (start: start, end: end, total: total);
}

class _MediaOrigin {
  _MediaOrigin({required this.originUrl, required this.headers});

  Uri originUrl;
  Map<String, String> headers;
  Uri? resolvedUrl;
  String? contentType;
  int? totalLength;
  int consecutiveRateLimitHits = 0;
  int? rateLimitBackoffUntilUs;
  int? rateLimitedUntilUs;

  void clearRateLimitState() {
    consecutiveRateLimitHits = 0;
    rateLimitBackoffUntilUs = null;
    rateLimitedUntilUs = null;
  }
}

class _LaneSlot {
  _LaneSlot(this.policy) : client = _createClient(policy);

  final PlaybackProxyPolicy policy;
  HttpClient client;
  bool busy = false;
  int cooldownUntilUs = 0;
  _Transfer? activeTransfer;

  static HttpClient _createClient(PlaybackProxyPolicy policy) => HttpClient()
    ..connectionTimeout = policy.upstreamTimeout
    ..idleTimeout = policy.idleConnectionTimeout
    ..autoUncompress = false
    ..maxConnectionsPerHost = 1;

  void resetClient() {
    close();
    client = _createClient(policy);
  }

  void close() {
    try {
      client.close(force: true);
    } catch (_) {
      // 忽略强关已释放连接时的异常。
    }
  }
}

class _Transfer {
  _Transfer({required this.slice, required this.slot, required this.origin});

  final InFlightSlice slice;
  final _LaneSlot slot;
  final _MediaOrigin origin;
  final Completer<void> aborted = Completer<void>();

  HttpClientRequest? activeRequest;
  Timer? drainTimer;
  bool cancelled = false;
  bool finished = false;
  bool socketInFlight = false;
  bool socketBroken = false;
  bool clientReset = false;

  void throwIfCancelled() {
    if (cancelled) throw const SliceCancelledException();
  }

  void cancelDrainTimer() {
    drainTimer?.cancel();
    drainTimer = null;
  }

  void finish() {
    finished = true;
    cancelDrainTimer();
    activeRequest = null;
  }

  void abort(Object reason) {
    if (cancelled || finished) return;
    cancelled = true;
    cancelDrainTimer();
    try {
      activeRequest?.abort();
    } catch (_) {}
    activeRequest = null;
    if (socketInFlight) {
      socketBroken = true;
      clientReset = true;
      slot.resetClient();
    }
    if (!aborted.isCompleted) aborted.complete();
    slice.fail(reason);
  }
}
