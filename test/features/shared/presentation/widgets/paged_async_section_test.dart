import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/shared/providers/paged_async_notifier.dart';
import 'package:sakuramedia/features/shared/widgets/paged_async_section.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_empty_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_error_state.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_paged_load_more_footer.dart';

import '../../../../support/pump_with_providers.dart';

void main() {
  testWidgets('首次加载渲染骨架，不触发重试或翻页', (tester) async {
    var reloads = 0;
    var loadMores = 0;
    await _pumpSection(
      tester,
      asyncState: const AsyncLoading<PagedListState<int>>(),
      onReload: () => reloads++,
      onLoadMore: () => loadMores++,
    );

    expect(find.byKey(const Key('section-skeleton')), findsOneWidget);
    expect(reloads, 0);
    expect(loadMores, 0);
  });

  testWidgets('首次失败渲染错误态并可重试', (tester) async {
    var reloads = 0;
    var loadMores = 0;
    await _pumpSection(
      tester,
      asyncState: AsyncError<PagedListState<int>>(
        StateError('boom'),
        StackTrace.empty,
      ),
      onReload: () => reloads++,
      onLoadMore: () => loadMores++,
    );

    expect(find.byType(AppErrorState), findsOneWidget);
    await tester.tap(find.widgetWithText(AppButton, '重试'));

    expect(reloads, 1);
    expect(loadMores, 0);
  });

  testWidgets('空结果渲染空态且不显示翻页页脚', (tester) async {
    var loadMores = 0;
    await _pumpSection(
      tester,
      asyncState: const AsyncData<PagedListState<int>>(PagedListState<int>()),
      onReload: () {},
      onLoadMore: () => loadMores++,
    );

    expect(find.byType(AppEmptyState), findsOneWidget);
    expect(find.byType(AppPagedLoadMoreFooter), findsNothing);
    expect(loadMores, 0);
  });

  testWidgets('有数据时渲染条目，翻页失败可重试', (tester) async {
    var loadMores = 0;
    await _pumpSection(
      tester,
      asyncState: const AsyncData<PagedListState<int>>(
        PagedListState<int>(
          items: <int>[0, 1],
          total: 10,
          hasMore: true,
          loadMoreErrorMessage: '下一页失败',
        ),
      ),
      onReload: () {},
      onLoadMore: () => loadMores++,
    );

    expect(find.byKey(const Key('item-0')), findsOneWidget);
    expect(find.byType(AppPagedLoadMoreFooter), findsOneWidget);

    await tester.tap(
      find.descendant(
        of: find.byType(AppPagedLoadMoreFooter),
        matching: find.text('重试'),
      ),
    );

    expect(loadMores, 1);
  });
}

Future<void> _pumpSection(
  WidgetTester tester, {
  required AsyncValue<PagedListState<int>> asyncState,
  required VoidCallback onReload,
  required VoidCallback onLoadMore,
}) {
  return pumpWithProviders(
    tester,
    home: Scaffold(
      body: CustomScrollView(
        slivers: <Widget>[
          SliverPagedAsyncSection<PagedListState<int>, int>(
            asyncState: asyncState,
            pagedOf: (state) => state,
            itemBuilder: (context, item, index) =>
                SizedBox(key: Key('item-$item'), height: 40),
            itemSpacing: 8,
            initialErrorMessage: '首次加载失败',
            emptyMessage: '暂无数据',
            onReload: onReload,
            onLoadMore: onLoadMore,
            skeletonBuilder: (context) =>
                const SizedBox(key: Key('section-skeleton'), height: 120),
          ),
        ],
      ),
    ),
    physicalSize: const Size(390, 700),
  );
}
