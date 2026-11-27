import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/downloads/providers/movie_subscription_manager_provider.dart';
import 'package:sakuramedia/features/downloads/widgets/movie_subscription_list_section.dart';
import 'package:sakuramedia/features/downloads/widgets/movie_subscription_status_tabs.dart';
import 'package:sakuramedia/features/movies/presentation/pages/shared/movie_summary_list_content.dart';
import 'package:sakuramedia/features/movies/presentation/providers/movie_summary_scope.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/interaction/refresh/app_page_refresh_scope.dart';

/// 「订阅管理」页（双端共用）：顶部状态分段签 + 列表主体。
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
          ),
        ),
      ],
    );
    if (mobile) return body;
    final managerProvider = movieSubscriptionManagerProvider(status);
    return AppPageRefreshScope(
      onRefresh: () async => ref.read(managerProvider.notifier).refresh(),
      child: body,
    );
  }
}

/// 「女优上新」全量列表页：订阅女优的本地最近影片。
class FollowPage extends StatelessWidget {
  const FollowPage({super.key, required this.mobile});

  final bool mobile;

  static const _desktopScope = MovieSummaryScope.subscribedActorsLatest();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return MovieSummaryListContent(
      scope: mobile
          ? MovieSummaryScope.subscribedActorsLatest(
              pageSize: 18,
              initialLoadErrorTextOverride: l10n.subscriptionFollowLoadFailed,
            )
          : _desktopScope,
      surfaceColor: mobile
          ? context.appColors.surfaceCard
          : context.appColors.surfaceElevated,
      contentKey: mobile
          ? const Key('mobile-follow-page')
          : const Key('desktop-follow-page'),
      scrollStorageKey: mobile
          ? const PageStorageKey<String>('mobile:follow:list')
          : null,
      sectionSpacing: mobile ? context.appSpacing.md : context.appSpacing.lg,
      registerPageRefresh: !mobile,
      enableRefresh: mobile,
      useMobileSelectionLayout: mobile,
      showHeader: false,
      emptyMessage: mobile
          ? l10n.subscriptionFollowEmptyDescription
          : l10n.subscriptionFollowEmpty,
      onRefreshFailure: mobile
          ? (_) => showToast(
              l10n.subscriptionRefreshFailed,
              tone: AppToastTone.error,
            )
          : null,
      onMovieTap: (context, movieNumber) =>
          (mobile
                  ? MobileRoutes.movieDetail(movieNumber: movieNumber)
                  : DesktopRoutes.movieDetail(
                      movieNumber: movieNumber,
                      fallbackPath: desktopFollowPath,
                    ))
              .push(context),
    );
  }
}
