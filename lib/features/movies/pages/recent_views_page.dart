import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/movies/providers/recent_views_provider.dart';
import 'package:sakuramedia/features/movies/widgets/recent_views_widgets.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/interaction/refresh/app_page_refresh_scope.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_adaptive_refresh_scroll_view.dart';

/// 「最近浏览」更多页（双端共用）：影片/女优混排的海报卡网格。
class RecentViewsPage extends ConsumerWidget {
  const RecentViewsPage({super.key, required this.mobile});

  final bool mobile;

  Future<void> _refresh(WidgetRef ref) async {
    ref.invalidate(recentViewsProvider);
    try {
      await ref.read(recentViewsProvider.future);
    } catch (_) {
      // 失败由 RecentViewsGridSliver 的内联错误条单通道呈现。
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sliver = SliverPadding(
      padding: mobile
          ? EdgeInsets.symmetric(vertical: context.appSpacing.md)
          : EdgeInsets.only(top: context.appSpacing.lg),
      sliver: RecentViewsGridSliver(
        onRetry: () => ref.invalidate(recentViewsProvider),
        onMovieTap: (movieNumber) =>
            (mobile
                    ? MobileRoutes.movieDetail(movieNumber: movieNumber)
                    : DesktopRoutes.movieDetail(
                        movieNumber: movieNumber,
                        fallbackPath: desktopRecentViewsPath,
                      ))
                .push(context),
        onActorTap: (actorId) =>
            (mobile
                    ? MobileRoutes.actorDetail(actorId: actorId)
                    : DesktopRoutes.actorDetail(
                        actorId: actorId,
                        fallbackPath: desktopRecentViewsPath,
                      ))
                .push(context),
      ),
    );
    if (mobile) {
      return AppAdaptiveRefreshScrollView(
        onRefresh: () => _refresh(ref),
        slivers: [sliver],
      );
    }
    return AppPageRefreshScope(
      onRefresh: () => _refresh(ref),
      child: CustomScrollView(slivers: [sliver]),
    );
  }
}
