import 'package:flutter/gestures.dart' show kSecondaryMouseButton;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/movies/data/movies_api.dart';
import 'package:sakuramedia/features/movies/providers/movie_detail_interaction_provider.dart';
import 'package:sakuramedia/features/movies/providers/movie_summary_provider.dart';
import 'package:sakuramedia/features/movies/widgets/movie_collection_feature_actions.dart';
import 'package:sakuramedia/features/movies/widgets/movie_summary_list_content.dart';
import 'package:sakuramedia/features/settings/widgets/movie_collection_rules_section.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/forms/app_text_field.dart';

import '../../support/pump_with_providers.dart';
import '../../support/test_api_bundle.dart';

Map<String, dynamic> _movie(int id, String num) => <String, dynamic>{
  'id': id,
  'movie_number': num,
  'title': num,
  'duration_minutes': 120,
  'heat': 0,
  'is_subscribed': false,
  'is_blacklisted': false,
  'can_play': false,
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('前缀提取覆盖常规、带数字中段、多段番号并过滤 FC2、纯数字无码与单字母前缀', () {
    const cases = <String, String?>{
      'OFJE-456': 'OFJE',
      'IBW-411z': 'IBW',
      '3DSVR-1846': '3DSVR',
      'XXX-AV-123': 'XXX-AV',
      '3D-MCB3DBD-25': '3D-MCB3DBD',
      'HEYDOUGA-4030-2113': 'HEYDOUGA',
      'MKBD-S143': 'MKBD',
      'MKBD-S143-1': 'MKBD',
      'STAR-600-V': 'STAR',
      'FC2-123456': null,
      'FC2-PPV-123456': null,
      '072625_001': null,
      'N0646': null,
      'A-001': null,
      '12-34-56': null,
    };
    cases.forEach((raw, want) {
      expect(extractMovieCollectionPrefix(raw), want, reason: raw);
    });
  });

  testWidgets('桌面端列表右键菜单经确认弹窗应用前缀，FC2 不展示该项', (tester) async {
    final bundle = await createTestApiBundle();
    addTearDown(bundle.dispose);
    void stub(String method, String path, Map<String, dynamic> body) =>
        bundle.adapter.enqueueJson(method: method, path: path, body: body);

    stub('GET', '/movies', <String, dynamic>{
      'items': <Map<String, dynamic>>[
        _movie(1, 'MIZD-101'),
        _movie(2, 'MIZD-102'),
        _movie(3, 'FC2-123456'),
      ],
      'page': 1,
      'page_size': 20,
      'total': 3,
    });
    stub('GET', '/movies/FC2-123456/collection-status', const <String, dynamic>{
      'movie_number': 'FC2-123456',
      'is_collection': false,
    });
    stub('GET', '/movies/MIZD-101/collection-status', const <String, dynamic>{
      'movie_number': 'MIZD-101',
      'is_collection': false,
    });
    stub(
      'POST',
      '/movies/collection-rules/prefixes/preview',
      const <String, dynamic>{
        'prefix': 'MIZD',
        'already_exists': false,
        'matched_total': 2,
        'will_mark_count': 2,
        'already_collection_count': 0,
        'skipped_owned_count': 0,
      },
    );
    stub('POST', '/movies/collection-rules/prefixes', const <String, dynamic>{
      'prefix': 'MIZD',
      'updated_count': 2,
      'updated_movie_numbers': <String>['MIZD-101', 'MIZD-102'],
    });

    await pumpWithProviders(
      tester,
      bundle: bundle,
      mobile: false,
      home: MovieSummaryListContent(
        scope: const MovieSummaryScope.actor(actorId: 42),
        mobile: false,
        onMovieTap: (_, _) {},
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(
      find.text('FC2-123456'),
      buttons: kSecondaryMouseButton,
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('加入合集规则'), findsNothing);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();

    await tester.tap(
      find.text('MIZD-101'),
      buttons: kSecondaryMouseButton,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('将前缀 MIZD 加入合集规则'));
    await tester.pumpAndSettle();
    expect(find.textContaining('库内命中 2 部，预计新标 2 部'), findsOneWidget);

    await tester.tap(find.text('加入并应用'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 4));
    expect(find.text('MIZD-101'), findsNothing);
    expect(find.text('MIZD-102'), findsNothing);
    expect(find.text('FC2-123456'), findsOneWidget);
  });

  testWidgets('快捷加入前缀会同步翻转详情页合集状态并刷新常驻设置页规则，已存在且无新片时早退提示', (
    tester,
  ) async {
    final bundle = await createTestApiBundle();
    addTearDown(bundle.dispose);
    bundle.adapter
      ..enqueueJson(
        method: 'GET',
        path: '/movies/collection-rules',
        body: const <String, dynamic>{
          'duration_threshold_minutes': 300,
          'number_prefixes': <String>['OFJE'],
          'number_suffixes': <String>[],
          'tag_names': <String>[],
        },
      )
      ..enqueueJson(
        method: 'POST',
        path: '/movies/collection-rules/prefixes/preview',
        body: const <String, dynamic>{
          'prefix': 'OFJE',
          'already_exists': true,
          'matched_total': 3,
          'will_mark_count': 0,
          'already_collection_count': 3,
          'skipped_owned_count': 0,
        },
      )
      ..enqueueJson(
        method: 'POST',
        path: '/movies/collection-rules/prefixes/preview',
        body: const <String, dynamic>{
          'prefix': 'MIZD',
          'already_exists': false,
          'matched_total': 1,
          'will_mark_count': 1,
          'already_collection_count': 0,
          'skipped_owned_count': 0,
        },
      )
      ..enqueueJson(
        method: 'POST',
        path: '/movies/collection-rules/prefixes',
        body: const <String, dynamic>{
          'prefix': 'MIZD',
          'updated_count': 1,
          'updated_movie_numbers': <String>['MIZD-101'],
        },
      )
      ..enqueueJson(
        method: 'GET',
        path: '/movies/collection-rules',
        body: const <String, dynamic>{
          'duration_threshold_minutes': 300,
          'number_prefixes': <String>['MIZD', 'OFJE'],
          'number_suffixes': <String>[],
          'tag_names': <String>[],
        },
      );

    bool? observedCollectionOverride;
    await pumpWithProviders(
      tester,
      bundle: bundle,
      mobile: true,
      home: SingleChildScrollView(
        child: Consumer(
          builder: (context, ref, _) {
            observedCollectionOverride = ref
                .watch(movieDetailInteractionProvider('MIZD-101'))
                .isCollectionOverride;
            return Column(
              children: [
                AppButton(
                  label: 'already-exists',
                  onPressed: () => confirmAndAddMovieCollectionPrefix(
                    context: context,
                    prefix: 'OFJE',
                    mobile: true,
                  ),
                ),
                AppButton(
                  label: 'add-mizd',
                  onPressed: () => confirmAndAddMovieCollectionPrefix(
                    context: context,
                    prefix: 'MIZD',
                    mobile: true,
                  ),
                ),
                const MovieCollectionRulesSection(mobile: true),
              ],
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 已存在且无新片时直接提示，不弹确认弹窗。
    await tester.tap(find.text('already-exists'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('collection-prefix-confirm-dialog')), findsNothing);
    await tester.pump(const Duration(seconds: 4));

    // 确认加入 MIZD 后：详情页合集态翻为 true，常驻设置卡片自动同步出 MIZD。
    await tester.tap(find.text('add-mizd'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('加入并应用'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 4));

    expect(observedCollectionOverride, isTrue);
    final prefixField = tester.widget<AppTextField>(
      find.byKey(const Key('collection-rules-prefixes')),
    );
    expect(prefixField.controller?.text, 'MIZD\nOFJE');
  });

  testWidgets('合集规则卡片支持加载、脏态禁用重算、保存保留下划线后缀并按 info 处理 409 冲突', (
    tester,
  ) async {
    final bundle = await createTestApiBundle();
    addTearDown(bundle.dispose);
    bundle.adapter
      ..enqueueJson(
        method: 'GET',
        path: '/movies/collection-rules',
        body: const <String, dynamic>{
          'duration_threshold_minutes': 300,
          'number_prefixes': <String>['CJOB', 'OFJE'],
          'number_suffixes': <String>['-V'],
          'tag_names': <String>['VR'],
        },
      )
      ..enqueueJson(
        method: 'PUT',
        path: '/movies/collection-rules',
        body: const <String, dynamic>{
          'duration_threshold_minutes': 300,
          'number_prefixes': <String>['MIZD', 'OFJE'],
          'number_suffixes': <String>['-V', '_001'],
          'tag_names': <String>['VR'],
          'recalculation_queued': true,
        },
      )
      ..enqueueJson(
        method: 'POST',
        path: '/system/jobs/movie_collection_recalculate/runs',
        statusCode: 202,
        body: const <String, dynamic>{'task_run_id': 100, 'state': 'pending'},
      )
      ..enqueueJson(
        method: 'POST',
        path: '/system/jobs/movie_collection_recalculate/runs',
        statusCode: 409,
        body: const <String, dynamic>{
          'error': <String, dynamic>{
            'code': 'task_conflict',
            'message': '任务已在运行中',
          },
        },
      );

    await pumpWithProviders(
      tester,
      bundle: bundle,
      mobile: false,
      home: const SingleChildScrollView(
        child: MovieCollectionRulesSection(mobile: false),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('collection-rules-prefixes')),
      'OFJE\nmizd',
    );
    await tester.enterText(
      find.byKey(const Key('collection-rules-suffixes')),
      '-v\n_001',
    );
    await tester.pump();

    // 有未保存改动时禁用全库重算，避免按旧规则重算。
    final recalcWhileDirty = tester.widget<AppButton>(
      find.byKey(const Key('collection-rules-recalc')),
    );
    expect(recalcWhileDirty.onPressed, isNull);

    await tester.tap(find.byKey(const Key('collection-rules-save')));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 4));
    final put = bundle.adapter.requests.firstWhere((r) => r.method == 'PUT');
    expect(put.body['number_prefixes'], <String>['MIZD', 'OFJE']);
    expect(put.body['number_suffixes'], <String>['-V', '_001']);

    await tester.tap(find.byKey(const Key('collection-rules-recalc')));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 4));
    expect(
      bundle.adapter.requests.any((r) => r.path.endsWith('/runs')),
      isTrue,
    );

    // 再次触发遇到 409 task_conflict，弹出任务运行中提示而非报错崩溃。
    await tester.tap(find.byKey(const Key('collection-rules-recalc')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('任务已在运行中'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    expect(tester.takeException(), isNull);
  });
}
