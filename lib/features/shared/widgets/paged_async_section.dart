import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/shared/providers/paged_async_notifier.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_empty_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_error_state.dart';
import 'package:sakuramedia/widgets/base/l10n/app_l10n.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_paged_load_more_footer.dart';

/// 分页 `AsyncNotifier` 的 Sliver「四态骨架」：
/// 首次加载骨架 → 首次失败重试 → 空态 → 逐条 [itemBuilder] + 底部加载更多页脚。
/// 必须直接放进 [CustomScrollView.slivers]。
class SliverPagedAsyncSection<S, T> extends StatelessWidget {
  const SliverPagedAsyncSection({
    super.key,
    required this.asyncState,
    required this.pagedOf,
    required this.itemBuilder,
    required this.itemSpacing,
    required this.initialErrorMessage,
    required this.emptyMessage,
    required this.onReload,
    required this.onLoadMore,
    this.initialRetryKey,
    required this.skeletonBuilder,
    this.footerTopSpacing,
    this.emptyBuilder,
    this.showLoadMoreFooter = true,
  });

  final AsyncValue<S> asyncState;
  final PagedListState<T> Function(S state) pagedOf;
  final Widget Function(BuildContext context, T item, int index) itemBuilder;
  final double itemSpacing;
  final String initialErrorMessage;
  final String emptyMessage;
  final VoidCallback onReload;
  final VoidCallback onLoadMore;
  final Key? initialRetryKey;
  final WidgetBuilder skeletonBuilder;
  final double? footerTopSpacing;
  final WidgetBuilder? emptyBuilder;
  final bool showLoadMoreFooter;

  @override
  Widget build(BuildContext context) {
    if (asyncState.isLoading && !asyncState.hasValue) {
      return SliverToBoxAdapter(child: skeletonBuilder(context));
    }
    if (asyncState.hasError && !asyncState.hasValue) {
      return SliverToBoxAdapter(
        child: AppErrorState(
          key: const Key('paged-async-error'),
          title: appL10n(context).baseActionFailed,
          message: initialErrorMessage,
          onRetry: onReload,
          retryKey: initialRetryKey,
        ),
      );
    }

    final paged = pagedOf(asyncState.requireValue);
    if (paged.items.isEmpty) {
      if (paged.filterUpdate.hasFailed) {
        return const SliverToBoxAdapter(child: SizedBox.shrink());
      }
      final builder = emptyBuilder;
      return SliverToBoxAdapter(
        child: builder != null
            ? builder(context)
            : AppEmptyState(
                key: const Key('paged-async-empty'),
                message: emptyMessage,
              ),
      );
    }

    final spacing = context.appSpacing;
    final items = paged.items;
    final showFooter =
        showLoadMoreFooter &&
        (paged.isLoadingMore || paged.loadMoreErrorMessage != null);
    final delegate = SliverChildBuilderDelegate(
      (context, index) => Padding(
        padding: EdgeInsets.only(bottom: itemSpacing),
        child: itemBuilder(context, items[index], index),
      ),
      childCount: items.length,
      addAutomaticKeepAlives: false,
    );
    final itemSliver = SliverList(delegate: delegate);

    if (!showFooter) {
      return itemSliver;
    }

    return SliverMainAxisGroup(
      slivers: [
        itemSliver,
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.only(top: footerTopSpacing ?? spacing.md),
            child: AppPagedLoadMoreFooter(
              key: const Key('paged-async-load-more-footer'),
              isLoading: paged.isLoadingMore,
              errorMessage: paged.loadMoreErrorMessage,
              onRetry: onLoadMore,
              retryKey: const Key('paged-async-load-more-retry'),
            ),
          ),
        ),
      ],
    );
  }
}

/// 「加载更多」页脚的订阅快照：只包含决定渲染的两个字段。
typedef PagedLoadMoreFooterSnapshot = ({bool isLoading, String? errorMessage});

/// 中立化 loadMore 状态，供列表本体的 `select` 使用，避免翻页状态翻转重建列表本体。
PagedListState<T> withoutLoadMoreStatus<T>(PagedListState<T> paged) =>
    paged.isLoadingMore || paged.loadMoreErrorMessage != null
    ? paged.copyWith(isLoadingMore: false, loadMoreErrorMessage: null)
    : paged;

/// 页脚间距档位（theme spacing token 名），在 build 时按 context 求值。
enum PagedFooterSpacing { none, sm, md, lg, xl }

double _resolveSpacing(BuildContext context, PagedFooterSpacing spacing) {
  final tokens = context.appSpacing;
  return switch (spacing) {
    PagedFooterSpacing.none => 0,
    PagedFooterSpacing.sm => tokens.sm,
    PagedFooterSpacing.md => tokens.md,
    PagedFooterSpacing.lg => tokens.lg,
    PagedFooterSpacing.xl => tokens.xl,
  };
}

/// 标准 footer 判定：无数据时返回 null（整段隐藏）；有数据时返回 loadMore 状态。
PagedLoadMoreFooterSnapshot? pagedLoadMoreFooterSnapshot<T>(
  PagedListState<T>? paged,
) {
  if (paged == null || paged.items.isEmpty) {
    return null;
  }
  return (
    isLoading: paged.isLoadingMore,
    errorMessage: paged.loadMoreErrorMessage,
  );
}

/// 分页列表共用的「加载更多」独立订阅页脚。
class PagedLoadMoreFooterSliver extends ConsumerWidget {
  const PagedLoadMoreFooterSliver({
    super.key,
    required this.watchFooter,
    required this.onLoadMore,
    this.topSpacing,
    this.bottomSpacing = PagedFooterSpacing.none,
    this.hiddenSpacing = PagedFooterSpacing.none,
    this.padWhenIdle = false,
  });

  final PagedLoadMoreFooterSnapshot? Function(WidgetRef ref) watchFooter;
  final void Function(WidgetRef ref) onLoadMore;
  final PagedFooterSpacing? topSpacing;
  final PagedFooterSpacing bottomSpacing;
  final PagedFooterSpacing hiddenSpacing;
  final bool padWhenIdle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final footer = watchFooter(ref);
    final active =
        footer != null && (footer.isLoading || footer.errorMessage != null);
    if (!active && !(footer != null && padWhenIdle)) {
      return _hiddenSliver(context);
    }
    return SliverToBoxAdapter(
      child: Column(
        children: [
          SizedBox(
            height: _resolveSpacing(
              context,
              topSpacing ?? PagedFooterSpacing.md,
            ),
          ),
          if (active)
            AppPagedLoadMoreFooter(
              isLoading: footer.isLoading,
              errorMessage: footer.errorMessage,
              onRetry: () => onLoadMore(ref),
            ),
          SizedBox(height: _resolveSpacing(context, bottomSpacing)),
        ],
      ),
    );
  }

  Widget _hiddenSliver(BuildContext context) {
    final spacing = _resolveSpacing(context, hiddenSpacing);
    if (spacing <= 0) {
      return const SliverToBoxAdapter(child: SizedBox.shrink());
    }
    return SliverToBoxAdapter(child: SizedBox(height: spacing));
  }
}
