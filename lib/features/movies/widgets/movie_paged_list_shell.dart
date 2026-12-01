import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_filter_result_loading_overlay.dart';
import 'package:sakuramedia/widgets/base/interaction/refresh/app_page_refresh_scope.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_adaptive_refresh_scroll_view.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_fixed_header_layout.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_paged_load_more_scope.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_pinned_list_header.dart';

/// 双端分页列表共用滚动与刷新壳：统一桌面固定顶栏与移动吸顶下拉刷新骨架。
class MoviePagedListShell extends StatelessWidget {
  const MoviePagedListShell({
    super.key,
    required this.mobile,
    required this.pinned,
    required this.scrollController,
    required this.headerKey,
    required this.isFilterLoading,
    required this.hasPreviousItems,
    required this.canLoadMore,
    required this.onLoadMore,
    required this.slivers,
    this.scrollStorageKey,
    this.surfaceColor,
    this.leading,
    this.header,
    this.onRefresh,
    this.registerPageRefresh,
    this.bottomBar,
  });

  final bool mobile;
  final bool pinned;
  final ScrollController scrollController;
  final GlobalKey headerKey;
  final bool isFilterLoading;
  final bool hasPreviousItems;
  final bool Function() canLoadMore;
  final Future<void> Function() onLoadMore;
  final List<Widget> slivers;
  final PageStorageKey<String>? scrollStorageKey;
  final Color? surfaceColor;
  final Widget? leading;
  final Widget? header;
  final Future<void> Function()? onRefresh;
  final bool? registerPageRefresh;
  final Widget? bottomBar;

  Widget _buildScrollView(List<Widget> bodySlivers) {
    final refresh = mobile ? onRefresh : null;
    final scrollView = refresh != null
        ? AppAdaptiveRefreshScrollView(
            key: scrollStorageKey,
            onRefresh: refresh,
            controller: scrollController,
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: bodySlivers,
          )
        : CustomScrollView(
            key: scrollStorageKey,
            controller: scrollController,
            slivers: bodySlivers,
          );
    return AppPagedLoadMoreScope(
      canLoadMore: canLoadMore,
      onLoadMore: onLoadMore,
      child: scrollView,
    );
  }

  @override
  Widget build(BuildContext context) {
    final sectionSpacing = mobile
        ? context.appSpacing.md
        : context.appSpacing.lg;
    final Widget body;
    if (pinned) {
      body = AppFilterResultLoadingOverlay(
        surfaceColor: surfaceColor,
        protectedHeaderKey: headerKey,
        scrollController: scrollController,
        isLoading: isFilterLoading,
        hasPreviousItems: hasPreviousItems,
        child: _buildScrollView(<Widget>[
          AppPinnedSliverSection(
            headerKey: headerKey,
            before: <Widget>[
              if (leading != null) SliverToBoxAdapter(child: leading),
            ],
            header: header ?? const SizedBox.shrink(),
            headerBottomSpacing: sectionSpacing,
            after: slivers,
          ),
        ]),
      );
    } else {
      body = AppFixedHeaderLayout(
        header: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ?leading,
            ?header,
            SizedBox(height: sectionSpacing),
          ],
        ),
        child: AppFilterResultLoadingOverlay(
          surfaceColor: surfaceColor,
          isLoading: isFilterLoading,
          hasPreviousItems: hasPreviousItems,
          child: _buildScrollView(slivers),
        ),
      );
    }

    final content = bottomBar == null
        ? body
        : Column(
            children: [
              Expanded(child: body),
              bottomBar!,
            ],
          );
    final shouldRegisterRefresh = registerPageRefresh ?? !mobile;
    if (!shouldRegisterRefresh || onRefresh == null) {
      return content;
    }
    return AppPageRefreshScope(onRefresh: onRefresh!, child: content);
  }
}
