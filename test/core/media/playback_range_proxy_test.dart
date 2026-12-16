import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:sakuramedia/core/media/playback_interleave.dart';
import 'package:sakuramedia/core/media/playback_proxy_policy.dart';
import 'package:sakuramedia/core/media/playback_range_proxy.dart';
import 'package:sakuramedia/core/network/network_proxy.dart';

import 'mp4_layout_fixture.dart';

const _cloud115UserAgent = 'Mozilla/5.0; Darwin/10.0; UDown/39.1.0';

void main() {
  HttpOverrides? previousHttpOverrides;
  NetworkProxyConfig? previousProxyConfig;

  setUp(() {
    previousHttpOverrides = HttpOverrides.current;
    previousProxyConfig = NetworkProxyRuntime.config;
    installNetworkProxyOverrides(null);
  });

  tearDown(() {
    HttpOverrides.global = previousHttpOverrides;
    NetworkProxyRuntime.update(previousProxyConfig);
  });

  for (final fastStart in <bool>[false, true]) {
    test('moov 交错异常时静态解析发出信号（${fastStart ? 'faststart' : '尾部'}）', () async {
      final file = buildMp4TestFile(abnormal: true, fastStart: fastStart);
      final h = await _startHarness(
        cacheKey: 'moov-layout',
        bodyBytes: file.bytes,
      );
      final signals = <PlaybackInterleaveSignal>[];
      final subscription = h.proxy.interleaveSignals.listen(signals.add);
      addTearDown(subscription.cancel);

      final response = await _get(
        h.localUrl,
        range: fastStart
            ? 'bytes=0-${file.moovStart + file.moovLength - 1}'
            : 'bytes=${file.moovStart}-${file.bytes.length - 1}',
      );

      expect(response.statusCode, HttpStatus.partialContent);
      expect(
        response.body,
        hasLength(
          fastStart ? file.moovStart + file.moovLength : file.moovLength,
        ),
      );
      await _waitUntil(() => signals.isNotEmpty);
      expect(signals.single.cacheKey, 'moov-layout');
      expect(signals.single.source, PlaybackInterleaveSource.mp4Layout);
      expect(signals.single.maxDistanceBytes, greaterThan(4000000000));
    });
  }

  test('先读尾部 free 再读 moov 仍能静态解析', () async {
    final file = buildMp4TestFile(
      abnormal: true,
      trailingFreeBytes: 1024 * 1024,
    );
    final h = await _startHarness(
      cacheKey: 'moov-after-free',
      bodyBytes: file.bytes,
    );
    final signals = <PlaybackInterleaveSignal>[];
    final subscription = h.proxy.interleaveSignals.listen(signals.add);
    addTearDown(subscription.cancel);

    final tailResponse = await _get(
      h.localUrl,
      range:
          'bytes=${file.bytes.length - 64 * 1024}-'
          '${file.bytes.length - 1}',
    );
    expect(tailResponse.statusCode, HttpStatus.partialContent);

    final moovResponse = await _get(
      h.localUrl,
      range:
          'bytes=${file.moovStart}-'
          '${file.moovStart + file.moovLength - 1}',
    );
    expect(moovResponse.statusCode, HttpStatus.partialContent);
    await _waitUntil(() => signals.isNotEmpty);
    expect(signals.single.source, PlaybackInterleaveSource.mp4Layout);
  });

  test('非 MP4 容器读到 moov 字节也不会做静态解析', () async {
    final moov = buildMoov(
      videoOffsets: <int>[
        for (var index = 0; index < 300; index++) index * 10000000,
      ],
      audioOffsets: <int>[
        for (var index = 0; index < 300; index++) 5000000000 + index * 10000000,
      ],
      useCo64: true,
    );
    final body =
        (BytesBuilder()
              ..add(<int>[0x1A, 0x45, 0xDF, 0xA3, 0x01, 0x00, 0x00, 0x00])
              ..add(List<int>.filled(1024 * 1024, 0))
              ..add(moov))
            .takeBytes();
    final h = await _startHarness(cacheKey: 'not-mp4', bodyBytes: body);
    final signals = <PlaybackInterleaveSignal>[];
    final subscription = h.proxy.interleaveSignals.listen(signals.add);
    addTearDown(subscription.cancel);

    final headResponse = await _get(h.localUrl, range: 'bytes=0-65535');
    expect(headResponse.statusCode, HttpStatus.partialContent);

    final moovStart = body.length - moov.length;
    final tailResponse = await _get(
      h.localUrl,
      range: 'bytes=$moovStart-${body.length - 1}',
    );
    expect(tailResponse.statusCode, HttpStatus.partialContent);

    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(signals, isEmpty);
  });

  test('follows redirect, forwards UA and retries one 403', () async {
    final h = await _startHarness(
      cacheKey: 'redirect-retry',
      failFirstVideoRequest: true,
      policy: cloud115PlaybackProxyPolicy.copyWith(
        initialSliceBytes: 64 * 1024,
        maxSliceBytes: 64 * 1024,
        retryDelay: const Duration(milliseconds: 20),
        requestCooldown: Duration.zero,
      ),
    );
    final response = await _get(h.localUrl, range: 'bytes=0-65535');

    expect(response.statusCode, HttpStatus.partialContent);
    expect(response.body, h.origin.bytes.sublist(0, 64 * 1024));
    expect(h.origin.redirectRequestCount, 2);
    expect(h.origin.videoRequestCount, greaterThanOrEqualTo(2));
    expect(h.origin.userAgents, everyElement(_cloud115UserAgent));
  });

  test('retries a 410 expired upstream range', () async {
    final h = await _startHarness(
      cacheKey: 'gone-retry',
      failFirstVideoRequest: true,
      failFirstVideoStatus: HttpStatus.gone,
      policy: cloud115PlaybackProxyPolicy.copyWith(
        initialSliceBytes: 64 * 1024,
        maxSliceBytes: 64 * 1024,
        retryDelay: const Duration(milliseconds: 20),
        requestCooldown: Duration.zero,
      ),
    );
    final response = await _get(h.localUrl, range: 'bytes=0-65535');

    expect(response.statusCode, HttpStatus.partialContent);
    expect(response.body, h.origin.bytes.sublist(0, 64 * 1024));
    expect(h.origin.videoRequestCount, greaterThanOrEqualTo(2));
  });

  test('new seek cancels the previous local request', () async {
    final h = await _startHarness(
      cacheKey: 'latest-seek-wins',
      stallFirstVideoAfterHeaders: true,
      policy: cloud115PlaybackProxyPolicy.copyWith(
        initialSliceBytes: 64 * 1024,
        maxSliceBytes: 64 * 1024,
        gracefulDrainTimeout: const Duration(milliseconds: 30),
        abortCooldown: const Duration(milliseconds: 30),
        requestCooldown: Duration.zero,
      ),
    );
    final first = _get(
      h.localUrl,
      range: 'bytes=0-65535',
    ).catchError((_) => _RangeResponse(0, Uint8List(0)));
    await _waitUntil(() => h.origin.videoRequestCount >= 1);

    final second = await _get(h.localUrl, range: 'bytes=131072-196607');
    await first;

    expect(second.statusCode, HttpStatus.partialContent);
    expect(second.body, h.origin.bytes.sublist(128 * 1024, 192 * 1024));
    expect(h.origin.videoRequestCount, greaterThanOrEqualTo(2));
  });

  test('cloud115 全局单车道跨不同媒体严格串行；local 允许并发 2', () async {
    final h115 = await _startHarness(
      cacheKey: 'single-lane-a',
      responseDelay: const Duration(milliseconds: 80),
    );
    final second115 = await h115.proxy.localUrlFor(
      h115.origin.startUrl,
      headers: const <String, String>{'User-Agent': _cloud115UserAgent},
      cacheKey: 'single-lane-b',
    );
    final responses115 = await Future.wait([
      _get(h115.localUrl, range: 'bytes=0-65535'),
      _get(second115, range: 'bytes=131072-196607'),
    ]);

    expect(
      responses115.map((response) => response.statusCode),
      everyElement(HttpStatus.partialContent),
    );
    expect(h115.origin.maxActiveVideoRequests, 1);

    final hLocal = await _startHarness(
      cacheKey: 'local-a',
      responseDelay: const Duration(milliseconds: 80),
      requireCloud115Ua: false,
      headers: const <String, String>{},
      policy: localPlaybackProxyPolicy.copyWith(
        initialSliceBytes: 64 * 1024,
        maxSliceBytes: 64 * 1024,
      ),
    );
    final secondLocal = await hLocal.proxy.localUrlFor(
      hLocal.origin.startUrl,
      headers: const <String, String>{},
      cacheKey: 'local-b',
    );
    final responsesLocal = await Future.wait([
      _get(hLocal.localUrl, range: 'bytes=0-65535'),
      _get(secondLocal, range: 'bytes=131072-196607'),
    ]);

    expect(
      responsesLocal.map((response) => response.statusCode),
      everyElement(HttpStatus.partialContent),
    );
    expect(hLocal.origin.maxActiveVideoRequests, 2);
  });

  test('a stalled media does not block another media', () async {
    final h = await _startHarness(
      cacheKey: 'stalled-media',
      stallFirstVideoBody: true,
    );
    final stalledRequest = _get(
      h.localUrl,
      range: 'bytes=0-65535',
    ).catchError((_) => _RangeResponse(0, Uint8List(0)));
    await _waitUntil(() => h.origin.videoRequestCount >= 1);

    final otherUrl = await h.proxy.localUrlFor(
      h.origin.startUrl,
      headers: const <String, String>{'User-Agent': _cloud115UserAgent},
      cacheKey: 'other-media',
    );
    final other = await _get(
      otherUrl,
      range: 'bytes=131072-196607',
    ).timeout(const Duration(milliseconds: 1500));

    expect(other.statusCode, HttpStatus.partialContent);
    expect(other.body, h.origin.bytes.sublist(128 * 1024, 192 * 1024));

    h.proxy.release('stalled-media');
    await stalledRequest.timeout(const Duration(milliseconds: 1500));
  });

  test('release 取消残留会话并释放闸门给新媒体', () async {
    final h = await _startHarness(
      cacheKey: 'stale-media',
      stallFirstVideoBody: true,
    );
    final staleRequest = _get(
      h.localUrl,
      range: 'bytes=0-65535',
    ).catchError((_) => _RangeResponse(0, Uint8List(0)));
    await _waitUntil(() => h.origin.videoRequestCount >= 1);

    final freshUrl = await h.proxy.localUrlFor(
      h.origin.startUrl,
      headers: const <String, String>{'User-Agent': _cloud115UserAgent},
      cacheKey: 'fresh-media',
    );
    final freshRequest = _get(freshUrl, range: 'bytes=131072-196607');
    await Future<void>.delayed(const Duration(milliseconds: 100));

    h.proxy.release('stale-media');

    final fresh = await freshRequest.timeout(
      const Duration(milliseconds: 1500),
    );
    expect(fresh.statusCode, HttpStatus.partialContent);
    expect(fresh.body, h.origin.bytes.sublist(128 * 1024, 192 * 1024));

    final stale = await staleRequest.timeout(
      const Duration(milliseconds: 1500),
    );
    expect(stale.statusCode, HttpStatus.serviceUnavailable);
  });

  test('reuses one upstream connection across sequential windows', () async {
    final h = await _startHarness(cacheKey: 'keep-alive');
    final response = await _get(h.localUrl, range: 'bytes=0-${192 * 1024 - 1}');

    expect(response.statusCode, HttpStatus.partialContent);
    expect(response.body, h.origin.bytes.sublist(0, 192 * 1024));
    expect(h.origin.requestedRanges, hasLength(3));
    expect(h.origin.activeUpstreamPorts, hasLength(1));
  });

  test('streams first bytes before the full upstream slice arrives', () async {
    final h = await _startHarness(
      cacheKey: 'streaming-first-byte',
      initialBodyBytes: 16 * 1024,
      bodyChunkDelay: const Duration(milliseconds: 600),
      policy: cloud115PlaybackProxyPolicy.copyWith(
        initialSliceBytes: 256 * 1024,
        maxSliceBytes: 256 * 1024,
        requestCooldown: Duration.zero,
      ),
    );
    final client = HttpClient();
    addTearDown(() => client.close(force: true));
    final stopwatch = Stopwatch()..start();
    final request = await client.getUrl(h.localUrl);
    request.headers.set(HttpHeaders.rangeHeader, 'bytes=0-${256 * 1024 - 1}');
    final response = await request.close();
    final firstChunkAt = Completer<int>();
    final body = BytesBuilder(copy: false);
    final subscription = response.listen((data) {
      if (!firstChunkAt.isCompleted) {
        firstChunkAt.complete(stopwatch.elapsedMilliseconds);
      }
      body.add(data);
    });

    final firstChunkMs = await firstChunkAt.future.timeout(
      const Duration(seconds: 2),
    );
    await subscription.asFuture<void>();

    expect(firstChunkMs, lessThan(400));
    expect(stopwatch.elapsedMilliseconds, greaterThan(500));
    expect(body.takeBytes(), h.origin.bytes.sublist(0, 256 * 1024));
  });

  test('times out a stalled upstream and releases the lane', () async {
    final h = await _startHarness(
      cacheKey: 'stalled-body',
      stallFirstVideoBody: true,
      policy: cloud115PlaybackProxyPolicy.copyWith(
        initialSliceBytes: 64 * 1024,
        maxSliceBytes: 64 * 1024,
        upstreamTimeout: const Duration(milliseconds: 100),
        retryDelay: const Duration(milliseconds: 10),
        maxAttempts: 1,
        requestCooldown: Duration.zero,
        abortCooldown: Duration.zero,
      ),
    );
    final stopwatch = Stopwatch()..start();
    final stalled = await _get(h.localUrl, range: 'bytes=0-65535');

    expect(stalled.statusCode, HttpStatus.gatewayTimeout);
    expect(stopwatch.elapsed, lessThan(const Duration(seconds: 1)));

    final nextStopwatch = Stopwatch()..start();
    final next = await _get(h.localUrl, range: 'bytes=65536-131071');
    expect(nextStopwatch.elapsed, lessThan(const Duration(seconds: 1)));
    expect(next.statusCode, HttpStatus.partialContent);
    expect(next.body, h.origin.bytes.sublist(64 * 1024, 128 * 1024));
  });

  test('open-ended range streams across slices and ends at total', () async {
    final h = await _startHarness(cacheKey: 'open-ended');
    const start = 128 * 1024;
    final response = await _get(h.localUrl, range: 'bytes=$start-');

    expect(response.statusCode, HttpStatus.partialContent);
    expect(response.body, h.origin.bytes.sublist(start));
    expect(h.origin.requestedRanges.first, 'bytes=$start-${start + 65536 - 1}');
    expect(h.origin.activeUpstreamPorts, hasLength(1));
  });

  test('suffix range probes total length and returns the tail', () async {
    final h = await _startHarness(cacheKey: 'suffix');
    final response = await _get(h.localUrl, range: 'bytes=-65536');

    expect(response.statusCode, HttpStatus.partialContent);
    expect(
      response.body,
      h.origin.bytes.sublist(h.origin.bytes.length - 65536),
    );
    expect(h.origin.requestedRanges.first, 'bytes=0-0');
  });

  test('disposed shared proxy is replaced by a fresh instance', () async {
    const policy = PlaybackProxyPolicy(
      providerKey: 'shared-restart-test',
      enabled: true,
    );
    final first = await LoopbackRangePlaybackProxy.shared(policy);
    addTearDown(first.dispose);

    final disposeFuture = first.dispose();
    final second = await LoopbackRangePlaybackProxy.shared(policy);
    addTearDown(second.dispose);
    await disposeFuture;

    expect(identical(first, second), isFalse);
  });

  test(
    'split video and audio roles share lane without cancelling each other',
    () async {
      final h = await _startHarness(
        cacheKey: 'split-roles',
        responseDelay: const Duration(milliseconds: 60),
        policy: cloud115PlaybackProxyPolicy.copyWith(
          maxConcurrentUpstreamRequests: 2,
          initialSliceBytes: 64 * 1024,
          maxSliceBytes: 64 * 1024,
          audioSliceBytes: 32 * 1024,
          requestCooldown: Duration.zero,
        ),
      );
      final videoUrl = playbackProxyUriWithRole(
        h.localUrl,
        role: playbackProxyVideoRole,
      );
      final audioUrl = playbackProxyUriWithRole(
        h.localUrl,
        role: playbackProxyAudioRole,
      );

      final responses = await Future.wait([
        _get(videoUrl, range: 'bytes=0-65535'),
        _get(audioUrl, range: 'bytes=131072-196607'),
      ]);

      expect(
        responses.map((response) => response.statusCode),
        everyElement(HttpStatus.partialContent),
      );
      expect(responses[0].body, h.origin.bytes.sublist(0, 64 * 1024));
      expect(responses[1].body, h.origin.bytes.sublist(128 * 1024, 192 * 1024));
      expect(h.origin.maxActiveVideoRequests, 2);
      expect(
        h.origin.requestedRanges,
        contains('bytes=131072-${131072 + 32 * 1024 - 1}'),
      );
    },
  );

  test(
    'audio role reuses cached moov tail bytes without upstream hit and skips interleave signal',
    () async {
      final file = buildMp4TestFile(abnormal: true, fastStart: false);
      final h = await _startHarness(
        cacheKey: 'split-moov-reuse',
        bodyBytes: file.bytes,
      );
      final signals = <PlaybackInterleaveSignal>[];
      final subscription = h.proxy.interleaveSignals.listen(signals.add);
      addTearDown(subscription.cancel);

      final videoUrl = playbackProxyUriWithRole(
        h.localUrl,
        role: playbackProxyVideoRole,
      );
      final audioUrl = playbackProxyUriWithRole(
        h.localUrl,
        role: playbackProxyAudioRole,
      );

      final videoMoovResponse = await _get(
        videoUrl,
        range: 'bytes=${file.moovStart}-${file.bytes.length - 1}',
      );
      expect(videoMoovResponse.statusCode, HttpStatus.partialContent);
      await _waitUntil(() => signals.isNotEmpty);
      final requestsAfterVideo = h.origin.videoRequestCount;

      final audioMoovResponse = await _get(
        audioUrl,
        range: 'bytes=${file.moovStart}-${file.bytes.length - 1}',
      );
      expect(audioMoovResponse.statusCode, HttpStatus.partialContent);
      expect(audioMoovResponse.body, videoMoovResponse.body);
      expect(h.origin.videoRequestCount, requestsAfterVideo);
      expect(signals, hasLength(1));
    },
  );

  test('跨次独立 Range 请求复用同一条 Keep-Alive 上游连接', () async {
    final h = await _startHarness(
      cacheKey: 'keep-alive-across-seeks',
      policy: cloud115PlaybackProxyPolicy.copyWith(
        initialSliceBytes: 64 * 1024,
        maxSliceBytes: 64 * 1024,
        requestCooldown: Duration.zero,
        abortCooldown: Duration.zero,
      ),
    );
    final first = await _get(h.localUrl, range: 'bytes=0-65535');
    final second = await _get(h.localUrl, range: 'bytes=131072-196607');

    expect(first.statusCode, HttpStatus.partialContent);
    expect(second.statusCode, HttpStatus.partialContent);
    expect(second.body, h.origin.bytes.sublist(128 * 1024, 192 * 1024));
    expect(h.origin.redirectRequestCount, 1);
    expect(h.origin.activeUpstreamPorts, hasLength(1));
  });

  test('顺序续读按倍率阶梯放大上游切片直至上限', () async {
    final h = await _startHarness(
      cacheKey: 'adaptive-slice',
      policy: cloud115PlaybackProxyPolicy.copyWith(
        initialSliceBytes: 32 * 1024,
        maxSliceBytes: 256 * 1024,
        requestCooldown: Duration.zero,
      ),
    );
    final response = await _get(h.localUrl, range: 'bytes=0-${500 * 1024 - 1}');

    expect(response.statusCode, HttpStatus.partialContent);
    expect(response.body, h.origin.bytes.sublist(0, 500 * 1024));
    expect(h.origin.requestedRanges, <String>[
      'bytes=0-${32 * 1024 - 1}',
      'bytes=${32 * 1024}-${(32 + 64) * 1024 - 1}',
      'bytes=${96 * 1024}-${(96 + 128) * 1024 - 1}',
      'bytes=${224 * 1024}-${(224 + 256) * 1024 - 1}',
      'bytes=${480 * 1024}-${500 * 1024 - 1}',
    ]);
  });

  test('遇到瞬时 403 115 pmt 时不重签直链，退避后沿用原地址恢复', () async {
    final h = await _startHarness(
      cacheKey: 'pmt-transient',
      failFirstVideoRequest: true,
      failFirstVideoStatus: HttpStatus.forbidden,
      failVideoBody: '{"status":403,"message":"115 pmt 3-2"}',
      policy: cloud115PlaybackProxyPolicy.copyWith(
        initialSliceBytes: 64 * 1024,
        maxSliceBytes: 64 * 1024,
        rateLimitBackoff: const Duration(milliseconds: 20),
        requestCooldown: Duration.zero,
      ),
    );
    final response = await _get(h.localUrl, range: 'bytes=0-65535');

    expect(response.statusCode, HttpStatus.partialContent);
    expect(response.body, h.origin.bytes.sublist(0, 64 * 1024));
    expect(h.origin.redirectRequestCount, 1);
    expect(h.origin.videoRequestCount, 2);
  });

  test('持续 403 115 pmt 触发熔断返回 503，冷却期内不再打上游，到期后可恢复', () async {
    final h = await _startHarness(
      cacheKey: 'pmt-circuit-breaker',
      failAllVideoRequests: true,
      failFirstVideoStatus: HttpStatus.forbidden,
      failVideoBody: '{"status":403,"message":"115 pmt 3-2"}',
      policy: cloud115PlaybackProxyPolicy.copyWith(
        initialSliceBytes: 64 * 1024,
        maxSliceBytes: 64 * 1024,
        maxAttempts: 2,
        rateLimitBackoff: const Duration(milliseconds: 120),
        requestCooldown: Duration.zero,
      ),
    );
    final first = await _get(h.localUrl, range: 'bytes=0-65535');
    expect(first.statusCode, HttpStatus.serviceUnavailable);
    expect(h.origin.redirectRequestCount, 1);
    expect(h.origin.videoRequestCount, 2);

    final duringCooldown = await _get(h.localUrl, range: 'bytes=0-65535');
    expect(duringCooldown.statusCode, HttpStatus.serviceUnavailable);
    expect(h.origin.redirectRequestCount, 1);
    expect(h.origin.videoRequestCount, 2);

    h.origin.failAllVideoRequests = false;
    await Future<void>.delayed(const Duration(milliseconds: 520));
    final recovered = await _get(h.localUrl, range: 'bytes=0-65535');
    expect(recovered.statusCode, HttpStatus.partialContent);
    expect(recovered.body, h.origin.bytes.sublist(0, 64 * 1024));
    expect(h.origin.redirectRequestCount, 1);
  });

  test('熔断冷却到期后探活遇到单次瞬时 115 pmt 仍按完整额度退避恢复', () async {
    final h = await _startHarness(
      cacheKey: 'pmt-reset-after-cooldown',
      failAllVideoRequests: true,
      failFirstVideoStatus: HttpStatus.forbidden,
      failVideoBody: '{"status":403,"message":"115 pmt 3-2"}',
      policy: cloud115PlaybackProxyPolicy.copyWith(
        initialSliceBytes: 64 * 1024,
        maxSliceBytes: 64 * 1024,
        maxAttempts: 2,
        rateLimitBackoff: const Duration(milliseconds: 80),
        requestCooldown: Duration.zero,
      ),
    );
    final tripped = await _get(h.localUrl, range: 'bytes=0-65535');
    expect(tripped.statusCode, HttpStatus.serviceUnavailable);
    expect(h.origin.videoRequestCount, 2);

    await Future<void>.delayed(const Duration(milliseconds: 360));
    h.origin.failAllVideoRequests = false;
    h.origin.failNextVideoCount = 1;

    final recovered = await _get(h.localUrl, range: 'bytes=0-65535');
    expect(recovered.statusCode, HttpStatus.partialContent);
    expect(recovered.body, h.origin.bytes.sublist(0, 64 * 1024));
    expect(h.origin.videoRequestCount, 4);
    expect(h.origin.redirectRequestCount, 1);
  });

  test('115 pmt 退避期间被新 seek 取消仍延续退避并累计触发熔断', () async {
    final rateLimitLogged = Completer<void>();
    final h = await _startHarness(
      cacheKey: 'pmt-backoff-across-cancel',
      failAllVideoRequests: true,
      failFirstVideoStatus: HttpStatus.forbidden,
      failVideoBody: '{"status":403,"message":"115 pmt 3-2"}',
      policy: cloud115PlaybackProxyPolicy.copyWith(
        initialSliceBytes: 64 * 1024,
        maxSliceBytes: 64 * 1024,
        maxAttempts: 2,
        rateLimitBackoff: const Duration(milliseconds: 150),
        requestCooldown: Duration.zero,
        abortCooldown: Duration.zero,
      ),
      onLog: (message) {
        if (message.contains('115 rate limit') &&
            !rateLimitLogged.isCompleted) {
          rateLimitLogged.complete();
        }
      },
    );
    final first = _get(
      h.localUrl,
      range: 'bytes=0-65535',
    ).catchError((_) => _RangeResponse(0, Uint8List(0)));
    await rateLimitLogged.future.timeout(const Duration(seconds: 2));

    final stopwatch = Stopwatch()..start();
    final second = await _get(h.localUrl, range: 'bytes=65536-131071');
    final elapsedMs = stopwatch.elapsedMilliseconds;
    await first;

    expect(second.statusCode, HttpStatus.serviceUnavailable);
    expect(elapsedMs, greaterThanOrEqualTo(110));
    expect(h.origin.videoRequestCount, 2);
    expect(h.origin.redirectRequestCount, 1);
  });

  test('视频下游暂停不阻塞分轨音频且无需 s=1 标记，并发始终不超 1', () async {
    final h = await _startHarness(
      cacheKey: 'split-decoupled-no-deadlock',
      policy: cloud115PlaybackProxyPolicy.copyWith(
        maxConcurrentUpstreamRequests: 1,
        initialSliceBytes: 32 * 1024,
        maxSliceBytes: 64 * 1024,
        audioSliceBytes: 32 * 1024,
        requestCooldown: Duration.zero,
        abortCooldown: Duration.zero,
      ),
    );
    final audioUrl = playbackProxyUriWithRole(
      h.localUrl,
      role: playbackProxyAudioRole,
    );

    final videoClient = HttpClient();
    addTearDown(() => videoClient.close(force: true));
    final videoReq = await videoClient.getUrl(h.localUrl);
    videoReq.headers.set(HttpHeaders.rangeHeader, 'bytes=0-${256 * 1024 - 1}');
    final videoBytes = BytesBuilder(copy: false);
    final videoResp = await videoReq.close();
    final pausedVideo = Completer<void>();
    late StreamSubscription<List<int>> videoSub;
    videoSub = videoResp.listen((chunk) {
      videoBytes.add(chunk);
      if (!pausedVideo.isCompleted) {
        videoSub.pause();
        pausedVideo.complete();
      }
    });
    addTearDown(videoSub.cancel);
    await pausedVideo.future.timeout(const Duration(seconds: 2));

    final audioResp = await _get(
      audioUrl,
      range: 'bytes=${512 * 1024}-${544 * 1024 - 1}',
    ).timeout(const Duration(seconds: 2));

    expect(audioResp.statusCode, HttpStatus.partialContent);
    expect(audioResp.body, h.origin.bytes.sublist(512 * 1024, 544 * 1024));
    expect(h.origin.maxActiveVideoRequests, 1);

    final videoDone = Completer<void>();
    videoSub.onDone(videoDone.complete);
    videoSub.resume();
    await videoDone.future.timeout(const Duration(seconds: 2));
    expect(videoBytes.takeBytes(), h.origin.bytes.sublist(0, 256 * 1024));
  });

  test('外挂音轨开放式 Range 部分命中头部缓存时不截断，复用缓存后无缝续传剩余字节', () async {
    final body = Uint8List.fromList(
      List<int>.generate(256 * 1024, (index) => index % 251),
    );
    final h = await _startHarness(
      cacheKey: 'audio-open-range-partial-head-cache',
      bodyBytes: body,
      policy: cloud115PlaybackProxyPolicy.copyWith(
        maxConcurrentUpstreamRequests: 1,
        initialSliceBytes: 64 * 1024,
        maxSliceBytes: 64 * 1024,
        audioSliceBytes: 64 * 1024,
        requestCooldown: Duration.zero,
        abortCooldown: Duration.zero,
      ),
    );
    final audioUrl = playbackProxyUriWithRole(
      h.localUrl,
      role: playbackProxyAudioRole,
    );

    final videoResp = await _get(h.localUrl, range: 'bytes=0-${64 * 1024 - 1}');
    expect(videoResp.statusCode, HttpStatus.partialContent);
    expect(h.origin.requestedRanges, <String>['bytes=0-${64 * 1024 - 1}']);

    h.origin.requestedRanges.clear();
    final audioResp = await _get(audioUrl, range: 'bytes=0-');

    expect(audioResp.statusCode, HttpStatus.partialContent);
    expect(audioResp.body, body);
    expect(h.origin.requestedRanges, <String>[
      'bytes=${64 * 1024}-${128 * 1024 - 1}',
      'bytes=${128 * 1024}-${192 * 1024 - 1}',
      'bytes=${192 * 1024}-${256 * 1024 - 1}',
    ]);
  });

  test('前向越界 Range 返回 416 且保持 Keep-Alive 连接不断开', () async {
    final body = Uint8List.fromList(
      List<int>.generate(128 * 1024, (index) => index % 251),
    );
    final h = await _startHarness(
      cacheKey: 'forward-out-of-range-416',
      bodyBytes: body,
      policy: cloud115PlaybackProxyPolicy.copyWith(
        maxConcurrentUpstreamRequests: 1,
        initialSliceBytes: 64 * 1024,
        maxSliceBytes: 64 * 1024,
        requestCooldown: Duration.zero,
        abortCooldown: Duration.zero,
      ),
    );

    final first416 = await _get(
      h.localUrl,
      range: 'bytes=${body.length}-${body.length + 1024}',
    );
    expect(first416.statusCode, HttpStatus.requestedRangeNotSatisfiable);
    expect(h.origin.videoRequestCount, 1);

    final second416 = await _get(h.localUrl, range: 'bytes=${body.length}-');
    expect(second416.statusCode, HttpStatus.requestedRangeNotSatisfiable);
    expect(h.origin.videoRequestCount, 1);

    final valid = await _get(h.localUrl, range: 'bytes=0-${64 * 1024 - 1}');
    expect(valid.statusCode, HttpStatus.partialContent);
    expect(valid.body, body.sublist(0, 64 * 1024));
    expect(h.origin.activeUpstreamPorts, hasLength(1));
  });

  test('重定向阶段被新 seek 取消后不会继续向目标直链发出僵尸请求', () async {
    final h = await _startHarness(
      cacheKey: 'cancel-during-redirect',
      redirectDelay: const Duration(milliseconds: 120),
      policy: cloud115PlaybackProxyPolicy.copyWith(
        maxConcurrentUpstreamRequests: 1,
        initialSliceBytes: 64 * 1024,
        maxSliceBytes: 64 * 1024,
        requestCooldown: Duration.zero,
        abortCooldown: Duration.zero,
      ),
    );
    final first = _get(
      h.localUrl,
      range: 'bytes=0-65535',
    ).catchError((_) => _RangeResponse(0, Uint8List(0)));
    await _waitUntil(() => h.origin.redirectRequestCount == 1);

    final second = await _get(h.localUrl, range: 'bytes=131072-196607');
    await first;

    expect(second.statusCode, HttpStatus.partialContent);
    expect(second.body, h.origin.bytes.sublist(128 * 1024, 192 * 1024));
    expect(h.origin.videoRequestCount, 1);
    expect(h.origin.requestedRanges, <String>['bytes=131072-196607']);
  });

  test('下游早断在 gracefulDrainTimeout 内自然排空，保留单连接且后续回跳 0 请求命中内存缓存', () async {
    final h = await _startHarness(
      cacheKey: 'graceful-drain-cache-hit',
      initialBodyBytes: 8 * 1024,
      bodyChunkDelay: const Duration(milliseconds: 60),
      policy: cloud115PlaybackProxyPolicy.copyWith(
        maxConcurrentUpstreamRequests: 1,
        initialSliceBytes: 64 * 1024,
        maxSliceBytes: 64 * 1024,
        gracefulDrainTimeout: const Duration(milliseconds: 250),
        abortCooldown: const Duration(milliseconds: 500),
        requestCooldown: Duration.zero,
      ),
    );

    // 模拟 mpv 读完前 8KB ftyp 后立即跳尾部 moov，触发旧请求取消。
    final first = _get(
      h.localUrl,
      range: 'bytes=0-65535',
    ).catchError((_) => _RangeResponse(0, Uint8List(0)));
    await _waitUntil(() => h.origin.videoRequestCount == 1);
    await Future<void>.delayed(const Duration(milliseconds: 20));

    final tailResp = await _get(
      h.localUrl,
      range:
          'bytes=${h.origin.bytes.length - 32 * 1024}-'
          '${h.origin.bytes.length - 1}',
    );
    await first;

    expect(tailResp.statusCode, HttpStatus.partialContent);
    expect(h.origin.activeUpstreamPorts, hasLength(1));

    // 回跳到 8192-65535（模拟 moov 读完回跳起播）：完全命中内存切片缓存，0 次上游请求！
    final requestsBeforeBackJump = h.origin.videoRequestCount;
    final backJump = await _get(h.localUrl, range: 'bytes=8192-65535');
    expect(backJump.statusCode, HttpStatus.partialContent);
    expect(backJump.body, h.origin.bytes.sublist(8192, 65536));
    expect(h.origin.videoRequestCount, requestsBeforeBackJump);
  });

  test('强断阻塞上游后全局等待 abortCooldown，不会被 localUrlFor 重载绕过', () async {
    final h = await _startHarness(
      cacheKey: 'global-cooldown-lock',
      urlSuffix: '?playback_attempt_id=a',
      stallFirstVideoAfterHeaders: true,
      policy: cloud115PlaybackProxyPolicy.copyWith(
        maxConcurrentUpstreamRequests: 1,
        initialSliceBytes: 64 * 1024,
        maxSliceBytes: 64 * 1024,
        gracefulDrainTimeout: const Duration(milliseconds: 20),
        abortCooldown: const Duration(milliseconds: 200),
        requestCooldown: Duration.zero,
      ),
    );
    final first = _get(
      h.localUrl,
      range: 'bytes=0-65535',
    ).catchError((_) => _RangeResponse(0, Uint8List(0)));
    await _waitUntil(() => h.origin.videoRequestCount >= 1);

    // 模拟重试 / 切分轨重新调用 localUrlFor（相同 key）仍受全局冷却约束。
    final reloadedSameKey = await h.proxy.localUrlFor(
      '${h.origin.startUrl}?playback_attempt_id=b',
      headers: const <String, String>{'User-Agent': _cloud115UserAgent},
      cacheKey: 'global-cooldown-lock',
    );
    final stopwatch = Stopwatch()..start();
    final second = await _get(reloadedSameKey, range: 'bytes=131072-196607');
    final elapsedMs = stopwatch.elapsedMilliseconds;
    await first;

    expect(second.statusCode, HttpStatus.partialContent);
    expect(second.body, h.origin.bytes.sublist(128 * 1024, 192 * 1024));
    expect(elapsedMs, greaterThanOrEqualTo(180));
  });

  test('同区段并发音视频请求在飞合并为 1 次上游请求', () async {
    final h = await _startHarness(
      cacheKey: 'in-flight-coalesce',
      responseDelay: const Duration(milliseconds: 80),
      policy: cloud115PlaybackProxyPolicy.copyWith(
        maxConcurrentUpstreamRequests: 1,
        initialSliceBytes: 64 * 1024,
        maxSliceBytes: 64 * 1024,
        audioSliceBytes: 64 * 1024,
        requestCooldown: Duration.zero,
      ),
    );
    final videoUrl = playbackProxyUriWithRole(
      h.localUrl,
      role: playbackProxyVideoRole,
    );
    final audioUrl = playbackProxyUriWithRole(
      h.localUrl,
      role: playbackProxyAudioRole,
    );

    final responses = await Future.wait([
      _get(videoUrl, range: 'bytes=0-65535'),
      _get(audioUrl, range: 'bytes=0-65535'),
    ]);

    expect(responses[0].statusCode, HttpStatus.partialContent);
    expect(responses[1].statusCode, HttpStatus.partialContent);
    expect(responses[0].body, h.origin.bytes.sublist(0, 64 * 1024));
    expect(responses[1].body, h.origin.bytes.sublist(0, 64 * 1024));
    expect(h.origin.videoRequestCount, 1);
  });

  test('内存切片缓存超出容量按 LRU 淘汰并保证重新拉取完整性', () async {
    final h = await _startHarness(
      cacheKey: 'lru-evict',
      policy: cloud115PlaybackProxyPolicy.copyWith(
        initialSliceBytes: 64 * 1024,
        maxSliceBytes: 64 * 1024,
        cacheCapacityBytes: 128 * 1024,
        requestCooldown: Duration.zero,
      ),
    );

    // 写入 3 个 64KB 切片，容量 128KB -> 最旧的 [0..64KB) 被淘汰。
    await _get(h.localUrl, range: 'bytes=0-65535');
    await _get(h.localUrl, range: 'bytes=65536-131071');
    await _get(h.localUrl, range: 'bytes=131072-196607');
    expect(h.origin.videoRequestCount, 3);

    // 命中仍在缓存的 [65536..131071] -> 不增加上游请求，并将其刷新为 MRU。
    final hit = await _get(h.localUrl, range: 'bytes=65536-131071');
    expect(hit.body, h.origin.bytes.sublist(65536, 131072));
    expect(h.origin.videoRequestCount, 3);

    // 读取已被淘汰的 [0..65535] -> 重新从上游拉取且字节完整。
    final miss = await _get(h.localUrl, range: 'bytes=0-65535');
    expect(miss.body, h.origin.bytes.sublist(0, 65536));
    expect(h.origin.videoRequestCount, 4);
  });
}

Future<({_RangeOrigin origin, LoopbackRangePlaybackProxy proxy, Uri localUrl})>
_startHarness({
  String cacheKey = 'test',
  PlaybackProxyPolicy? policy,
  String urlSuffix = '',
  Map<String, String> headers = const <String, String>{
    'User-Agent': _cloud115UserAgent,
  },
  void Function(String message)? onLog,
  bool failFirstVideoRequest = false,
  bool failAllVideoRequests = false,
  int failFirstVideoStatus = HttpStatus.forbidden,
  String? failVideoBody,
  Duration redirectDelay = Duration.zero,
  Duration responseDelay = Duration.zero,
  bool stallFirstVideoBody = false,
  bool stallFirstVideoAfterHeaders = false,
  int initialBodyBytes = 0,
  Duration bodyChunkDelay = Duration.zero,
  bool requireCloud115Ua = true,
  Uint8List? bodyBytes,
}) async {
  final origin = await _RangeOrigin.start(
    failFirstVideoRequest: failFirstVideoRequest,
    failAllVideoRequests: failAllVideoRequests,
    failFirstVideoStatus: failFirstVideoStatus,
    failVideoBody: failVideoBody,
    redirectDelay: redirectDelay,
    responseDelay: responseDelay,
    stallFirstVideoBody: stallFirstVideoBody,
    stallFirstVideoAfterHeaders: stallFirstVideoAfterHeaders,
    initialBodyBytes: initialBodyBytes,
    bodyChunkDelay: bodyChunkDelay,
    requireCloud115Ua: requireCloud115Ua,
    bodyBytes: bodyBytes,
  );
  final proxy = await LoopbackRangePlaybackProxy.create(
    policy:
        policy ??
        cloud115PlaybackProxyPolicy.copyWith(
          initialSliceBytes: 64 * 1024,
          maxSliceBytes: 64 * 1024,
          requestCooldown: Duration.zero,
        ),
    onLog: onLog,
  );
  addTearDown(() async {
    await proxy.dispose();
    await origin.stop();
  });
  final localUrl = await proxy.localUrlFor(
    '${origin.startUrl}$urlSuffix',
    headers: headers,
    cacheKey: cacheKey,
  );
  return (origin: origin, proxy: proxy, localUrl: localUrl);
}

class _RangeResponse {
  const _RangeResponse(this.statusCode, this.body);

  final int statusCode;
  final Uint8List body;
}

Future<_RangeResponse> _get(Uri url, {required String range}) async {
  final client = HttpClient();
  try {
    final request = await client.getUrl(url);
    request.headers.set(HttpHeaders.rangeHeader, range);
    final response = await request.close();
    final body = BytesBuilder(copy: false);
    await for (final chunk in response) {
      body.add(chunk);
    }
    return _RangeResponse(response.statusCode, body.takeBytes());
  } finally {
    client.close(force: true);
  }
}

Future<void> _waitUntil(bool Function() condition) async {
  final deadline = DateTime.now().add(const Duration(seconds: 2));
  while (!condition() && DateTime.now().isBefore(deadline)) {
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
  expect(condition(), isTrue);
}

class _RangeOrigin {
  _RangeOrigin._(
    this._server,
    this.bytes, {
    required this.failFirstVideoRequest,
    required this.failAllVideoRequests,
    required this.failFirstVideoStatus,
    required this.failVideoBody,
    required this.redirectDelay,
    required this.responseDelay,
    required this.stallFirstVideoBody,
    required this.stallFirstVideoAfterHeaders,
    required this.initialBodyBytes,
    required this.bodyChunkDelay,
    required this.requireCloud115Ua,
  });

  final HttpServer _server;
  final Uint8List bytes;
  final bool failFirstVideoRequest;
  bool failAllVideoRequests;
  int failNextVideoCount = 0;
  final int failFirstVideoStatus;
  final String? failVideoBody;
  final Duration redirectDelay;
  final Duration responseDelay;
  final bool stallFirstVideoBody;
  final bool stallFirstVideoAfterHeaders;
  final int initialBodyBytes;
  final Duration bodyChunkDelay;
  final bool requireCloud115Ua;
  final List<String> userAgents = <String>[];
  final Set<int> activeUpstreamPorts = <int>{};
  final List<String> requestedRanges = <String>[];
  int redirectRequestCount = 0;
  int videoRequestCount = 0;
  int activeVideoRequests = 0;
  int maxActiveVideoRequests = 0;

  String get startUrl => 'http://127.0.0.1:${_server.port}/start';

  static Future<_RangeOrigin> start({
    bool failFirstVideoRequest = false,
    bool failAllVideoRequests = false,
    int failFirstVideoStatus = HttpStatus.forbidden,
    String? failVideoBody,
    Duration redirectDelay = Duration.zero,
    Duration responseDelay = Duration.zero,
    bool stallFirstVideoBody = false,
    bool stallFirstVideoAfterHeaders = false,
    int initialBodyBytes = 0,
    Duration bodyChunkDelay = Duration.zero,
    bool requireCloud115Ua = true,
    Uint8List? bodyBytes,
  }) async {
    final bytes =
        bodyBytes ??
        Uint8List.fromList(
          List<int>.generate(2 * 1024 * 1024, (index) => index % 251),
        );
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final origin = _RangeOrigin._(
      server,
      bytes,
      failFirstVideoRequest: failFirstVideoRequest,
      failAllVideoRequests: failAllVideoRequests,
      failFirstVideoStatus: failFirstVideoStatus,
      failVideoBody: failVideoBody,
      redirectDelay: redirectDelay,
      responseDelay: responseDelay,
      stallFirstVideoBody: stallFirstVideoBody,
      stallFirstVideoAfterHeaders: stallFirstVideoAfterHeaders,
      initialBodyBytes: initialBodyBytes,
      bodyChunkDelay: bodyChunkDelay,
      requireCloud115Ua: requireCloud115Ua,
    );
    server.listen(origin._handle);
    return origin;
  }

  Future<void> stop() => _server.close(force: true);

  Future<void> _handle(HttpRequest request) async {
    final response = request.response;
    if (request.uri.path == '/start') {
      redirectRequestCount++;
      if (redirectDelay > Duration.zero) {
        await Future<void>.delayed(redirectDelay);
      }
      response
        ..statusCode = HttpStatus.found
        ..headers.set(HttpHeaders.locationHeader, '/video');
      await response.close();
      return;
    }
    if (request.uri.path != '/video') {
      response.statusCode = HttpStatus.notFound;
      await response.close();
      return;
    }

    videoRequestCount++;
    final range = request.headers.value(HttpHeaders.rangeHeader);
    if (range != null) {
      requestedRanges.add(range);
    }
    final remotePort = request.connectionInfo?.remotePort;
    if (remotePort != null) {
      activeUpstreamPorts.add(remotePort);
    }
    final userAgent = request.headers.value(HttpHeaders.userAgentHeader);
    if (userAgent != null) {
      userAgents.add(userAgent);
    }
    if (requireCloud115Ua && userAgent != _cloud115UserAgent) {
      response.statusCode = HttpStatus.forbidden;
      await response.close();
      return;
    }
    if (failAllVideoRequests ||
        failNextVideoCount > 0 ||
        (failFirstVideoRequest && videoRequestCount == 1)) {
      if (failNextVideoCount > 0) {
        failNextVideoCount--;
      }
      response.statusCode = failFirstVideoStatus;
      if (failVideoBody != null) {
        response.write(failVideoBody);
      }
      await response.close();
      return;
    }

    activeVideoRequests++;
    if (activeVideoRequests > maxActiveVideoRequests) {
      maxActiveVideoRequests = activeVideoRequests;
    }
    try {
      if (responseDelay > Duration.zero) {
        await Future<void>.delayed(responseDelay);
      }
      final match = RegExp(r'bytes=(\d+)-(\d*)').firstMatch(range ?? '');
      final start = match == null ? 0 : int.parse(match.group(1)!);
      final endText = match?.group(2) ?? '';
      final rawEnd = endText.isEmpty ? bytes.length - 1 : int.parse(endText);
      if (start >= bytes.length || start > rawEnd) {
        response
          ..statusCode = HttpStatus.requestedRangeNotSatisfiable
          ..headers.set(
            HttpHeaders.contentRangeHeader,
            'bytes */${bytes.length}',
          )
          ..headers.contentLength = 0;
        await response.close();
        return;
      }
      final end = math.min(rawEnd, bytes.length - 1);
      final slice = bytes.sublist(start, end + 1);
      response
        ..statusCode = HttpStatus.partialContent
        ..headers.set(
          HttpHeaders.contentRangeHeader,
          'bytes $start-$end/${bytes.length}',
        )
        ..headers.contentLength = slice.length
        ..headers.contentType = ContentType('video', 'mp4')
        ..bufferOutput = false;

      if (stallFirstVideoBody && videoRequestCount == 1) {
        response.add(const <int>[]);
        await response.flush();
        await Future<void>.delayed(const Duration(seconds: 2));
        return;
      }

      if (stallFirstVideoAfterHeaders && videoRequestCount == 1) {
        response.add(slice.sublist(0, 1));
        await response.flush();
        await Future<void>.delayed(const Duration(seconds: 2));
        return;
      }

      if (bodyChunkDelay > Duration.zero && initialBodyBytes > 0) {
        final first = math.min(initialBodyBytes, slice.length);
        response.add(slice.sublist(0, first));
        await response.flush();
        await Future<void>.delayed(bodyChunkDelay);
        response.add(slice.sublist(first));
      } else {
        response.add(slice);
      }
      await response.close();
    } catch (_) {
      await response.close();
    } finally {
      activeVideoRequests--;
    }
  }
}
