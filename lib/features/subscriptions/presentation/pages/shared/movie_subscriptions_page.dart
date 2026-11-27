import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/subscriptions/presentation/providers/movie_subscription_manager_provider.dart';
import 'package:sakuramedia/features/subscriptions/presentation/widgets/movie_subscription_list_section.dart';
import 'package:sakuramedia/features/subscriptions/presentation/widgets/movie_subscription_status_tabs.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/interaction/refresh/app_page_refresh_scope.dart';

/// 「订阅管理」页（双端共用）：状态分段签固定在顶，下面是可滚动的列表主体。
class MovieSubscriptionsPage extends ConsumerWidget {
  const MovieSubscriptionsPage({super.key, required this.mobile});

  final bool mobile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(movieSubscriptionStatusSelectionProvider);
    final body = Column(
      key: Key(
        mobile
            ? 'mobile-movie-subscriptions-page'
            : 'desktop-movie-subscriptions-page',
      ),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const MovieSubscriptionStatusTabs(),
        SizedBox(height: context.appSpacing.sm),
        Expanded(
          child: MovieSubscriptionListSection(
            key: ValueKey(status),
            mobile: mobile,
            onOpenMovie: (context, movieNumber) => (mobile
                    ? MobileRoutes.movieDetail(movieNumber: movieNumber)
                    : DesktopRoutes.movieDetail(
                        movieNumber: movieNumber,
                        fallbackPath: desktopMovieSubscriptionsPath,
                      ))
                .push(context),
            onOpenDownloads: (context, movieNumber) => (mobile
                    ? MobileRoutes.downloadTasks(movieNumber: movieNumber)
                    : DesktopRoutes.downloadTasks(movieNumber: movieNumber))
                .go(context),
          ),
        ),
      ],
    );
    if (mobile) {
      return body;
    }
    final managerProvider = movieSubscriptionManagerProvider(status);
    return AppPageRefreshScope(
      onRefresh: () async => ref.read(managerProvider.notifier).refresh(),
      child: body,
    );
  }
}
