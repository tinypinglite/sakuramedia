import 'package:flutter_test/flutter_test.dart';
import 'package:sakuramedia/features/downloads/data/movie_subscription_dto.dart';
import 'package:sakuramedia/features/downloads/data/movie_subscriptions_api.dart';
import 'package:sakuramedia/l10n/app_localizations_zh.dart';

import '../../../support/test_api_bundle.dart';

void main() {
  test(
    'getSubscriptions encodes enums, trims search, and omits unset or blank search',
    () async {
      final bundle = await createTestApiBundle();
      addTearDown(bundle.dispose);
      final api = MovieSubscriptionsApi(apiClient: bundle.apiClient);

      for (var i = 0; i < 3; i++) {
        bundle.adapter.enqueueJson(
          method: 'GET',
          path: '/movie-subscriptions',
          body: <String, dynamic>{
            'items': const <Map<String, dynamic>>[],
            'page': 1,
            'page_size': 20,
            'total': 0,
          },
        );
      }

      await api.getSubscriptions();
      await api.getSubscriptions(
        page: 2,
        pageSize: 50,
        status: MovieSubscriptionStatus.exhausted,
        sort: MovieSubscriptionSort.attemptCountDesc,
        search: '  ABP-123  ',
      );
      // 空白 search 不应下发，避免把「全部」搜成空结果。
      await api.getSubscriptions(search: '   ');

      expect(bundle.adapter.requests[0].uri.queryParameters, <String, String>{
        'page': '1',
        'page_size': '20',
      });
      expect(bundle.adapter.requests[1].uri.queryParameters, <String, String>{
        'page': '2',
        'page_size': '50',
        'status': 'exhausted',
        'sort': 'attempt_count:desc',
        'search': 'ABP-123',
      });
      expect(
        bundle.adapter.requests[2].uri.queryParameters.containsKey('search'),
        isFalse,
      );
    },
  );

  group('MovieSubscriptionListItemDto rules', () {
    final zh = AppLocalizationsZh();

    test('仅缺资源 / 已放弃 / 查询出错允许重置查询', () {
      const expected = <String, bool>{
        'imported': false,
        'downloading': false,
        // 文件已在盘上，重新找种子只会白下一遍。
        'import_failed': false,
        'exhausted': true,
        // 待查由后端按 state_not_actionable 跳过，前端不给按钮。
        'pending': false,
        'missing': true,
        'failed': true,
      };

      for (final entry in expected.entries) {
        final item = MovieSubscriptionListItemDto.fromJson(<String, dynamic>{
          'movie_number': 'A-1',
          'status': entry.key,
        });
        expect(item.canResetSearch, entry.value, reason: entry.key);
      }
    });

    test('已导入但媒体被删除的 import_failed 行单独显示为媒体已删除', () {
      final removed = MovieSubscriptionListItemDto.fromJson(<String, dynamic>{
        'movie_number': 'A-3',
        'status': 'import_failed',
        'import_status': 'completed',
      });
      final failed = MovieSubscriptionListItemDto.fromJson(<String, dynamic>{
        'movie_number': 'A-4',
        'status': 'import_failed',
        'import_status': 'failed',
      });

      expect(removed.isImportedMediaRemoved, isTrue);
      expect(removed.displayStatusLabel(zh), '媒体已删除');
      expect(failed.isImportedMediaRemoved, isFalse);
      expect(failed.displayStatusLabel(zh), '导入失败');
    });
  });
}
