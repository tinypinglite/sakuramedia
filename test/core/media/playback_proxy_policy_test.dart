import 'package:flutter_test/flutter_test.dart';
import 'package:media_kit/media_kit.dart';
import 'package:sakuramedia/core/media/playback_proxy_policy.dart';
import 'package:sakuramedia/core/media/playback_source.dart';
import 'package:sakuramedia/core/media/playback_user_agent.dart';

void main() {
  test(
    'cloud115 opts in with global single-lane slice policy and settle debounce',
    () {
      final policy = playbackProxyPolicyForProvider(
        cloud115PlaybackProviderKey,
      );

      expect(policy.enabled, isTrue);
      expect(policy.maxConcurrentUpstreamRequests, 1);
      expect(policy.initialSliceBytes, 1 * 1024 * 1024);
      expect(policy.maxSliceBytes, 4 * 1024 * 1024);
      expect(policy.audioSliceBytes, 1 * 1024 * 1024);
      expect(policy.cacheCapacityBytes, 32 * 1024 * 1024);
      expect(policy.gracefulDrainTimeout, const Duration(milliseconds: 200));
      expect(policy.abortCooldown, const Duration(milliseconds: 500));
      expect(policy.rateLimitBackoff, const Duration(milliseconds: 1200));
      expect(policy.seekSettleInterval, const Duration(milliseconds: 140));
      expect(policy.keepAlive, isTrue);
      expect(policy.idleConnectionTimeout, const Duration(seconds: 15));
      expect(policy.defaultUpstreamHeaders['Referer'], 'https://115.com/');
    },
  );

  test('local and guangyapan opt in to the unified slice gateway', () {
    for (final providerKey in <String>[
      localPlaybackProviderKey,
      guangyapanPlaybackProviderKey,
    ]) {
      final policy = playbackProxyPolicyForProvider(providerKey);
      expect(policy.enabled, isTrue);
      expect(policy.maxConcurrentUpstreamRequests, 2);
      expect(policy.initialSliceBytes, 2 * 1024 * 1024);
      expect(policy.maxSliceBytes, 8 * 1024 * 1024);
      expect(policy.audioSliceBytes, 2 * 1024 * 1024);
      expect(policy.cacheCapacityBytes, 32 * 1024 * 1024);
      expect(policy.gracefulDrainTimeout, const Duration(milliseconds: 80));
      expect(policy.abortCooldown, Duration.zero);
      expect(policy.seekSettleInterval, Duration.zero);
      expect(policy.keepAlive, isTrue);
    }
    expect(playbackProxyPolicyForProvider('unknown').enabled, isFalse);
  });

  test('explicit provider extras win over user-agent inference', () {
    final media = Media(
      'https://example.test/fallback.mp4',
      extras: playbackExtrasForProvider(localPlaybackProviderKey),
      httpHeaders: const <String, String>{
        'User-Agent': cloud115PlaybackUserAgent,
      },
    );

    expect(playbackProviderKeyForMedia(media), localPlaybackProviderKey);
    expect(playbackProxyPolicyForMedia(media).enabled, isTrue);
  });

  test('local and guangyapan cache keys drop signed URL volatility', () {
    for (final providerKey in <String>[
      localPlaybackProviderKey,
      guangyapanPlaybackProviderKey,
    ]) {
      final policy = playbackProxyPolicyForProvider(providerKey);
      final first = playbackProxyCacheKey(
        providerKey: providerKey,
        policy: policy,
        url:
            'https://api.test/media/42/play/?expires=1&signature=a'
            '&delivery=proxy&playback_attempt_id=one',
      );
      final second = playbackProxyCacheKey(
        providerKey: providerKey,
        policy: policy,
        url:
            'https://api.test/media/42/play/?expires=2&signature=b'
            '&delivery=proxy&playback_attempt_id=two',
      );

      expect(first, '$providerKey:api.test/media/42/play/');
      expect(second, first);
    }
  });

  test('cloud115 user agent remains a fallback for unmarked media', () {
    final media = Media(
      'https://example.test/video.mp4',
      httpHeaders: const <String, String>{
        'User-Agent': cloud115PlaybackUserAgent,
      },
    );

    expect(playbackProviderKeyForMedia(media), cloud115PlaybackProviderKey);
  });

  test('cache key drops volatile query values but keeps identity values', () {
    const policy = cloud115PlaybackProxyPolicy;
    final first = playbackProxyCacheKey(
      providerKey: cloud115PlaybackProviderKey,
      policy: policy,
      url:
          'https://api.test/media/42/play/?expires=1&signature=a'
          '&playback_attempt_id=one',
    );
    final second = playbackProxyCacheKey(
      providerKey: cloud115PlaybackProviderKey,
      policy: policy,
      url:
          'https://api.test/media/42/play/?expires=2&signature=b'
          '&playback_attempt_id=two',
    );
    final differentIdentity = playbackProxyCacheKey(
      providerKey: cloud115PlaybackProviderKey,
      policy: policy,
      url: 'https://api.test/media/42/play/?media_ids=1,2&expires=1',
    );

    expect(first, 'cloud115:api.test/media/42/play/');
    expect(second, first);
    expect(differentIdentity, isNot(first));
  });

  test('playbackProxyUriWithRole sets stream role query parameter', () {
    final uri = Uri.parse('http://127.0.0.1:8080/v?k=cloud115%3Atest');
    final audio = playbackProxyUriWithRole(uri, role: playbackProxyAudioRole);

    expect(audio.queryParameters['k'], 'cloud115:test');
    expect(audio.queryParameters['r'], playbackProxyAudioRole);
  });
}
