import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:media_kit/media_kit.dart';
import 'package:sakuramedia/core/media/media_source_metadata.dart';
import 'package:sakuramedia/core/media/playback_interleave.dart';
import 'package:sakuramedia/core/media/playback_range_proxy.dart';
import 'package:sakuramedia/core/media/playback_source.dart';
import 'package:sakuramedia/core/media/playback_user_agent.dart';
import 'package:sakuramedia/core/media/throttling_player.dart';

import '../../support/test_playlist_player.dart';

void main() {
  late TestPlaylistPlayer nativePlayer;
  ThrottlingPlayer? player;

  Media cloud115Media([
    String url = 'http://api.local/media/42/play/?expires=1',
    Duration? start,
  ]) => Media(
    url,
    extras: playbackExtrasForProvider(cloud115PlaybackProviderKey),
    httpHeaders: const {'User-Agent': cloud115PlaybackUserAgent},
    start: start,
  );

  setUp(() {
    nativePlayer = TestPlaylistPlayer();
  });

  tearDown(() async {
    await player?.dispose();
  });

  test('seek 立即执行', () async {
    player = ThrottlingPlayer(platformPlayer: nativePlayer);
    await player!.seek(const Duration(seconds: 15));

    expect(nativePlayer.calls, ['seek:15']);
  });

  test('rewriteMediaForWebPlayback 强制 /media/{id}/play 使用 delivery=proxy', () {
    final original = Media(
      'http://api.local:38000/media/42/play/?expires=123&signature=abc&delivery=redirect&playback_attempt_id=xyz',
      extras: const <String, dynamic>{'provider': 'cloud115'},
      httpHeaders: const <String, String>{'User-Agent': 'custom'},
      start: const Duration(seconds: 10),
      end: const Duration(seconds: 60),
    );
    final rewritten = rewriteMediaForWebPlayback(original);
    final uri = Uri.parse(rewritten.uri);

    expect(uri.path, '/media/42/play/');
    expect(uri.queryParameters['delivery'], 'proxy');
    expect(uri.queryParameters['expires'], '123');
    expect(uri.queryParameters['signature'], 'abc');
    expect(uri.queryParameters['playback_attempt_id'], 'xyz');
    expect(rewritten.extras, original.extras);
    expect(rewritten.httpHeaders, original.httpHeaders);
    expect(rewritten.start, original.start);
    expect(rewritten.end, original.end);

    final withoutDelivery = Media(
      'http://api.local:38000/media/42/play/index.m3u8?expires=123&signature=abc',
    );
    expect(
      Uri.parse(rewriteMediaForWebPlayback(withoutDelivery).uri).queryParameters['delivery'],
      'proxy',
    );

    final untouched = Media('http://api.local:38000/media/merged-play/stream.mp4?media_ids=1,2');
    expect(identical(rewriteMediaForWebPlayback(untouched), untouched), isTrue);
  });

  test('Cloud115 打开前应用本地网关播放属性', () async {
    player = ThrottlingPlayer(
      platformPlayer: nativePlayer,
      playbackProxy: _FakePlaybackRangeProxy(),
    );
    await player!.open(
      Playlist([
        Media(
          'https://example.test/video.mp4',
          httpHeaders: const {'User-Agent': cloud115PlaybackUserAgent},
        ),
      ]),
    );

    expect(nativePlayer.properties, <String, String>{
      'cache-on-disk': 'no',
      'cache-secs': '20',
      'demuxer-max-bytes': '134217728',
      'demuxer-max-back-bytes': '67108864',
      'network-timeout': '20',
    });
    expect(nativePlayer.calls.last, 'open');
  });

  test('Cloud115 媒体打开前改写到 loopback 地址', () async {
    final proxy = _FakePlaybackRangeProxy();
    player = ThrottlingPlayer(
      platformPlayer: nativePlayer,
      playbackProxy: proxy,
    );

    await player!.open(
      Playlist([
        Media(
          'http://api.local/media/42/play/?expires=1&signature=x'
          '&playback_attempt_id=attempt',
          httpHeaders: const {'User-Agent': cloud115PlaybackUserAgent},
        ),
      ]),
    );

    final opened = nativePlayer.state.playlist.medias.single;
    expect(opened.uri, startsWith('http://127.0.0.1:1234/v?k='));
    expect(proxy.requests.single.originUrl, contains('/media/42/play/'));
    expect(
      proxy.requests.single.headers['User-Agent'],
      cloud115PlaybackUserAgent,
    );
    expect(proxy.requests.single.cacheKey, 'cloud115:api.local/media/42/play/');
    expect(
      originalMediaUriFromExtras(opened.extras),
      contains('/media/42/play/'),
    );
  });

  test('Cloud115 Playlist 保留 index、起止位置和 extras', () async {
    final proxy = _FakePlaybackRangeProxy();
    player = ThrottlingPlayer(
      platformPlayer: nativePlayer,
      playbackProxy: proxy,
    );
    final originalUrl = 'http://api.local/media/43/play/?expires=1';

    await player!.open(
      Playlist([
        Media('http://api.local/filesystem/1.mp4'),
        Media(
          originalUrl,
          extras: const <String, dynamic>{'foo': 'bar'},
          httpHeaders: const {'User-Agent': cloud115PlaybackUserAgent},
          start: const Duration(seconds: 5),
          end: const Duration(seconds: 30),
        ),
      ], index: 1),
    );

    final playlist = nativePlayer.state.playlist;
    final opened = playlist.medias[1];
    expect(playlist.index, 1);
    expect(opened.uri, startsWith('http://127.0.0.1:1234/v?k='));
    expect(opened.start, const Duration(seconds: 5));
    expect(opened.end, const Duration(seconds: 30));
    expect(opened.extras?['foo'], 'bar');
    expect(originalMediaUriFromExtras(opened.extras), originalUrl);
    expect(playlist.medias[0].uri, 'http://api.local/filesystem/1.mp4');
  });

  test('已改写的 Cloud115 媒体再次 open 不会二次代理', () async {
    final proxy = _FakePlaybackRangeProxy();
    player = ThrottlingPlayer(
      platformPlayer: nativePlayer,
      playbackProxy: proxy,
    );

    await player!.open(
      Playlist([
        Media(
          'http://api.local/media/42/play/?expires=1',
          httpHeaders: const {'User-Agent': cloud115PlaybackUserAgent},
        ),
      ]),
    );
    final firstOpenUrl = nativePlayer.state.playlist.medias.single.uri;

    await player!.open(nativePlayer.state.playlist);

    expect(nativePlayer.state.playlist.medias.single.uri, firstOpenUrl);
    expect(proxy.requests, hasLength(1));
    expect(proxy.releasedKeys, isEmpty);
  });

  test('同一播放器切换 Cloud115 媒体时只释放上一条媒体会话', () async {
    final proxy = _FakePlaybackRangeProxy();
    player = ThrottlingPlayer(
      platformPlayer: nativePlayer,
      playbackProxy: proxy,
    );

    await player!.open(
      Playlist([
        Media(
          'http://api.local/media/42/play/?expires=1',
          httpHeaders: const {'User-Agent': cloud115PlaybackUserAgent},
        ),
      ]),
    );
    await player!.open(
      Playlist([
        Media(
          'http://api.local/media/43/play/?expires=1',
          httpHeaders: const {'User-Agent': cloud115PlaybackUserAgent},
        ),
      ]),
    );

    expect(proxy.releasedKeys, <String>['cloud115:api.local/media/42/play/']);
    expect(proxy.requests.last.cacheKey, 'cloud115:api.local/media/43/play/');
  });

  test('销毁播放器时释放本地代理会话', () async {
    final proxy = _FakePlaybackRangeProxy();
    player = ThrottlingPlayer(
      platformPlayer: nativePlayer,
      playbackProxy: proxy,
    );
    await player!.open(
      Playlist([
        Media(
          'http://api.local/media/42/play/?expires=1',
          httpHeaders: const {'User-Agent': cloud115PlaybackUserAgent},
        ),
      ]),
    );

    await player!.dispose();
    player = null;

    expect(proxy.releasedKeys, <String>['cloud115:api.local/media/42/play/']);
  });

  test('Cloud115 HLS 保持原地址，避免把 m3u8 当普通文件代理', () async {
    final proxy = _FakePlaybackRangeProxy();
    player = ThrottlingPlayer(
      platformPlayer: nativePlayer,
      playbackProxy: proxy,
    );
    const originalUrl =
        'http://api.local/media/merged-play/index.m3u8'
        '?media_ids=1,2&expires=1&signature=x';

    await player!.open(
      Playlist([
        Media(
          originalUrl,
          httpHeaders: const {'User-Agent': cloud115PlaybackUserAgent},
        ),
      ]),
    );

    expect(nativePlayer.state.playlist.medias.single.uri, originalUrl);
    expect(proxy.requests, isEmpty);
  });

  test('未启用代理的 provider 和普通媒体保持原地址', () async {
    final proxy = _FakePlaybackRangeProxy();
    player = ThrottlingPlayer(
      platformPlayer: nativePlayer,
      playbackProxy: proxy,
    );
    const originalUrl = 'http://api.local/media/44/play/?expires=1';

    await player!.open(
      Playlist([
        Media(
          originalUrl,
          extras: playbackExtrasForProvider('unknown'),
          httpHeaders: const {'User-Agent': defaultPlaybackUserAgent},
        ),
      ]),
    );

    expect(nativePlayer.state.playlist.medias.single.uri, originalUrl);
    expect(proxy.requests, isEmpty);
    expect(nativePlayer.properties, isEmpty);
  });

  test('local 和 guangyapan 媒体打开前也改写到 loopback 地址', () async {
    final proxy = _FakePlaybackRangeProxy();
    player = ThrottlingPlayer(
      platformPlayer: nativePlayer,
      playbackProxy: proxy,
    );

    await player!.open(
      Playlist([
        Media(
          'http://api.local/media/44/play/?expires=1&signature=a'
          '&delivery=proxy',
          extras: playbackExtrasForProvider(localPlaybackProviderKey),
          httpHeaders: const {'User-Agent': defaultPlaybackUserAgent},
        ),
        Media(
          'http://api.local/media/45/play/?expires=1&signature=b'
          '&delivery=redirect',
          extras: playbackExtrasForProvider(guangyapanPlaybackProviderKey),
          httpHeaders: const {'User-Agent': defaultPlaybackUserAgent},
        ),
      ]),
    );

    final medias = nativePlayer.state.playlist.medias;
    expect(
      medias.map((media) => media.uri),
      everyElement(startsWith('http://127.0.0.1:1234/v?k=')),
    );
    expect(proxy.requests.map((request) => request.cacheKey), <String>[
      'local:api.local/media/44/play/',
      'guangyapan:api.local/media/45/play/',
    ]);
    expect(nativePlayer.properties, <String, String>{
      'cache-on-disk': 'no',
      'cache-secs': '20',
      'demuxer-max-bytes': '134217728',
      'demuxer-max-back-bytes': '67108864',
      'network-timeout': '20',
    });
  });

  test('同一播放器从 Cloud115 切回普通媒体时恢复 media_kit 默认缓存策略', () async {
    player = ThrottlingPlayer(
      platformPlayer: nativePlayer,
      playbackProxy: _FakePlaybackRangeProxy(),
    );
    await player!.open(
      Playlist([
        Media(
          'http://api.local/media/42/play/?expires=1',
          httpHeaders: const {'User-Agent': cloud115PlaybackUserAgent},
        ),
      ]),
    );

    await player!.open(Playlist([Media('https://example.test/reset.mp4')]));

    expect(nativePlayer.properties, <String, String>{
      'cache-on-disk': 'yes',
      'cache-secs': '3600000',
      'demuxer-max-bytes': '33554432',
      'demuxer-max-back-bytes': '33554432',
      'network-timeout': '5',
    });
  });

  test('resolveSplitAudioTrackUri 为代理媒体附带音频角色参数，普通媒体返回原地址', () async {
    player = ThrottlingPlayer(
      platformPlayer: nativePlayer,
      playbackProxy: _FakePlaybackRangeProxy(),
    );
    await player!.open(
      Media(
        'http://api.local/media/42/play/?expires=1',
        extras: playbackExtrasForProvider(cloud115PlaybackProviderKey),
      ),
    );

    expect(
      player!.resolveSplitAudioTrackUri(
        'http://api.local/media/42/play/?expires=1',
      ),
      'http://127.0.0.1:1234/v?k=cloud115%3Aapi.local%2Fmedia%2F42%2Fplay%2F&r=a',
    );

    await player!.open(Media('https://example.test/direct.mp4'));
    expect(
      player!.resolveSplitAudioTrackUri('https://example.test/direct.mp4'),
      'https://example.test/direct.mp4',
    );
  });

  test('Cloud115 短时间内连续 seek 走尾沿防抖，稳定后只执行最后一次目标', () async {
    player = ThrottlingPlayer(
      platformPlayer: nativePlayer,
      playbackProxy: _FakePlaybackRangeProxy(),
    );
    await player!.open(cloud115Media());
    nativePlayer.calls.clear();

    await player!.seek(const Duration(seconds: 10));
    await player!.seek(const Duration(seconds: 20));
    await player!.seek(const Duration(seconds: 35));
    await player!.seek(const Duration(seconds: 50));

    expect(nativePlayer.calls, isEmpty);

    await Future<void>.delayed(const Duration(milliseconds: 220));
    expect(nativePlayer.calls, <String>['seek:50']);
  });

  test('Cloud115 传入 immediate=true 立即执行并作废过期防抖目标', () async {
    player = ThrottlingPlayer(
      platformPlayer: nativePlayer,
      playbackProxy: _FakePlaybackRangeProxy(),
    );
    await player!.open(cloud115Media());
    nativePlayer.calls.clear();

    await player!.seek(const Duration(seconds: 10));
    expect(nativePlayer.calls, isEmpty);

    await player!.seek(const Duration(seconds: 65), immediate: true);
    expect(nativePlayer.calls, <String>['seek:65']);

    await Future<void>.delayed(const Duration(milliseconds: 220));
    expect(nativePlayer.calls, <String>['seek:65']);
  });

  test('本地媒体连续 seek 不引入额外防抖延迟', () async {
    player = ThrottlingPlayer(
      platformPlayer: nativePlayer,
      playbackProxy: _FakePlaybackRangeProxy(),
    );
    await player!.open(
      Media(
        'http://api.local/media/44/play/?expires=1',
        extras: playbackExtrasForProvider(localPlaybackProviderKey),
        httpHeaders: const {'User-Agent': defaultPlaybackUserAgent},
      ),
    );
    nativePlayer.calls.clear();

    await player!.seek(const Duration(seconds: 10));
    await player!.seek(const Duration(seconds: 20));

    expect(nativePlayer.calls, <String>['seek:10', 'seek:20']);
  });

  test('jump、next、previous、remove、stop 与自动连播切集都会取消尚未落地的防抖尾跳', () async {
    player = ThrottlingPlayer(
      platformPlayer: nativePlayer,
      playbackProxy: _FakePlaybackRangeProxy(),
    );
    await player!.open(
      Playlist([
        cloud115Media(),
        cloud115Media('http://api.local/media/43/play/?expires=1'),
      ]),
    );
    nativePlayer.calls.clear();

    await player!.seek(const Duration(seconds: 30));
    await player!.jump(1);
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(nativePlayer.calls, <String>['jump:1']);

    nativePlayer.calls.clear();
    await player!.seek(const Duration(seconds: 32));
    await player!.previous();
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(nativePlayer.calls, <String>['previous']);

    nativePlayer.calls.clear();
    await player!.seek(const Duration(seconds: 34));
    await player!.next();
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(nativePlayer.calls, <String>['next']);

    nativePlayer.calls.clear();
    await player!.seek(const Duration(seconds: 36));
    nativePlayer.select(0, Duration.zero);
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(nativePlayer.calls, isEmpty);

    nativePlayer.calls.clear();
    await player!.seek(const Duration(seconds: 38));
    await player!.remove(1);
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(nativePlayer.calls, <String>['remove:1']);

    nativePlayer.calls.clear();
    await player!.seek(const Duration(seconds: 40));
    await player!.stop();
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(nativePlayer.calls, <String>['stop']);
  });

  test('open 后 state.playlist 短暂为空的启动窗内仍保留 115 防抖与代理键', () async {
    final emptyPlaylistNative = _EmptyStartupPlaylistPlayer();
    player = ThrottlingPlayer(
      platformPlayer: emptyPlaylistNative,
      playbackProxy: _FakePlaybackRangeProxy(),
    );
    await player!.open(cloud115Media());
    emptyPlaylistNative.calls.clear();

    expect(player!.activePlaybackProxyKey, 'cloud115:api.local/media/42/play/');
    await player!.seek(const Duration(seconds: 10));
    await player!.seek(const Duration(seconds: 25));
    expect(emptyPlaylistNative.calls, isEmpty);

    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(emptyPlaylistNative.calls, <String>['seek:25']);
  });

  test('Cloud115 防抖窗内 pendingSeekBasePosition 随连续相对跳转递增', () async {
    player = ThrottlingPlayer(
      platformPlayer: nativePlayer,
      playbackProxy: _FakePlaybackRangeProxy(),
    );
    await player!.open(cloud115Media());
    nativePlayer.select(0, const Duration(seconds: 30));
    nativePlayer.calls.clear();

    for (var i = 0; i < 4; i++) {
      final base = player!.pendingSeekBasePosition ?? player!.state.position;
      await player!.seek(base + const Duration(seconds: 2));
    }

    expect(nativePlayer.calls, isEmpty);
    expect(player!.pendingSeekBasePosition, const Duration(seconds: 38));

    await Future<void>.delayed(const Duration(milliseconds: 220));
    expect(nativePlayer.calls, <String>['seek:38']);
  });

  test('同源重载（仅易变签名变化）保留同 cacheKey 不提前调用 release', () async {
    final proxy = _FakePlaybackRangeProxy();
    player = ThrottlingPlayer(
      platformPlayer: nativePlayer,
      playbackProxy: proxy,
    );
    await player!.open(
      cloud115Media(
        'http://api.local/media/42/play/?expires=1&playback_attempt_id=a',
      ),
    );
    await player!.open(
      cloud115Media(
        'http://api.local/media/42/play/?expires=2&playback_attempt_id=b',
      ),
    );

    expect(proxy.releasedKeys, isEmpty);
    expect(proxy.requests, hasLength(2));
  });

  test('在飞 seek 期间收到防抖窗内新目标会等待尾沿稳定再执行', () async {
    final slowNative = _SlowSeekTestPlayer();
    player = ThrottlingPlayer(
      platformPlayer: slowNative,
      playbackProxy: _FakePlaybackRangeProxy(),
    );
    await player!.open(cloud115Media());
    slowNative.calls.clear();

    final firstFuture = player!.seek(
      const Duration(seconds: 10),
      immediate: true,
    );
    await Future<void>.delayed(const Duration(milliseconds: 20));
    await player!.seek(const Duration(seconds: 20));
    slowNative.completeCurrentSeek();
    await firstFuture;

    expect(slowNative.calls, <String>['seek:10']);
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(slowNative.calls, <String>['seek:10', 'seek:20']);
  });

  test('super.seek 抛错时清空 pendingSeekBasePosition', () async {
    final throwingNative = _ThrowingSeekTestPlayer();
    player = ThrottlingPlayer(
      platformPlayer: throwingNative,
      playbackProxy: _FakePlaybackRangeProxy(),
    );
    await player!.open(cloud115Media());

    throwingNative.failNextSeek = true;
    await expectLater(
      player!.seek(const Duration(seconds: 12), immediate: true),
      throwsStateError,
    );
    expect(player!.pendingSeekBasePosition, isNull);
  });

  test('activePlaybackProxyKey 忽略非本地代理直链中的 k 查询参数', () async {
    player = ThrottlingPlayer(
      platformPlayer: nativePlayer,
      playbackProxy: _FakePlaybackRangeProxy(),
    );
    await player!.open(
      Media('https://cdnfhnfile.115cdn.net/video.mp4?k=remote-sign&t=123'),
    );

    expect(player!.activePlaybackProxyKey, isNull);
  });

  test('stop 后重新 open 剩余播放列表保留剩余集代理键并仅释放被删集', () async {
    final proxy = _FakePlaybackRangeProxy();
    player = ThrottlingPlayer(
      platformPlayer: nativePlayer,
      playbackProxy: proxy,
    );
    await player!.open(
      Playlist([
        cloud115Media(),
        cloud115Media('http://api.local/media/43/play/?expires=1'),
      ]),
    );
    final remaining = nativePlayer.state.playlist.medias.toList()..removeAt(0);
    await player!.stop();
    await player!.open(Playlist(remaining, index: 0));

    expect(proxy.releasedKeys, <String>['cloud115:api.local/media/42/play/']);
    expect(player!.activePlaybackProxyKey, 'cloud115:api.local/media/43/play/');
  });
}

class _SlowSeekTestPlayer extends TestPlaylistPlayer {
  Completer<void>? _pending;

  @override
  Future<void> seek(Duration position) async {
    calls.add('seek:${position.inSeconds}');
    final completer = Completer<void>();
    _pending = completer;
    await completer.future;
  }

  void completeCurrentSeek() {
    final completer = _pending;
    _pending = null;
    if (completer != null && !completer.isCompleted) {
      completer.complete();
    }
  }
}

class _ThrowingSeekTestPlayer extends TestPlaylistPlayer {
  bool failNextSeek = false;

  @override
  Future<void> seek(Duration position) async {
    calls.add('seek:${position.inSeconds}');
    if (failNextSeek) {
      failNextSeek = false;
      throw StateError('seek failed');
    }
  }
}

class _EmptyStartupPlaylistPlayer extends TestPlaylistPlayer {
  @override
  Future<void> open(Playable playable, {bool play = true}) async {
    calls.add('open');
    state = state.copyWith(playlist: const Playlist([]));
  }
}

class _FakePlaybackRangeProxy implements PlaybackRangeProxy {
  final List<({String originUrl, Map<String, String> headers, String cacheKey})>
  requests = [];
  final List<String> releasedKeys = <String>[];

  @override
  Future<Uri> localUrlFor(
    String originUrl, {
    required Map<String, String> headers,
    required String cacheKey,
  }) async {
    requests.add((originUrl: originUrl, headers: headers, cacheKey: cacheKey));
    return Uri.parse('http://127.0.0.1:1234/v?k=$cacheKey');
  }

  @override
  void release(String cacheKey) {
    releasedKeys.add(cacheKey);
  }

  @override
  Stream<PlaybackInterleaveSignal> get interleaveSignals =>
      const Stream<PlaybackInterleaveSignal>.empty();

  @override
  void noteUserSeek() {}

  @override
  Future<void> dispose() async {}
}
