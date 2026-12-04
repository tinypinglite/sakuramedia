import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/downloads/data/movie_subscription_dto.dart';
import 'package:sakuramedia/features/downloads/providers/movie_subscription_manager_provider.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/navigation/app_tab_bar.dart';

/// 状态分段签展示顺序：「全部」默认打头，待办与归档状态依次排列。
const List<MovieSubscriptionStatus?> kMovieSubscriptionStatusTabs =
    <MovieSubscriptionStatus?>[
      null,
      MovieSubscriptionStatus.missing,
      MovieSubscriptionStatus.exhausted,
      MovieSubscriptionStatus.importFailed,
      MovieSubscriptionStatus.failed,
      MovieSubscriptionStatus.pending,
      MovieSubscriptionStatus.downloading,
      MovieSubscriptionStatus.imported,
    ];

bool _needsAttention(MovieSubscriptionStatus? status) =>
    status == MovieSubscriptionStatus.exhausted ||
    status == MovieSubscriptionStatus.importFailed ||
    status == MovieSubscriptionStatus.failed;

String _labelOf(AppLocalizations l10n, MovieSubscriptionStatus? status) {
  if (status == MovieSubscriptionStatus.importFailed) {
    return l10n.subscriptionStatusNotImported;
  }
  return status?.label(l10n) ?? l10n.subscriptionStatusAll;
}

/// 订阅管理页顶部状态分段签，自带独立计数角标。
class MovieSubscriptionStatusTabs extends ConsumerStatefulWidget {
  const MovieSubscriptionStatusTabs({super.key});

  @override
  ConsumerState<MovieSubscriptionStatusTabs> createState() =>
      _MovieSubscriptionStatusTabsState();
}

class _MovieSubscriptionStatusTabsState
    extends ConsumerState<MovieSubscriptionStatusTabs>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  int _indexOf(MovieSubscriptionStatus? status) {
    final index = kMovieSubscriptionStatusTabs.indexOf(status);
    return index >= 0 ? index : 0;
  }

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: kMovieSubscriptionStatusTabs.length,
      initialIndex: _indexOf(
        ref.read(movieSubscriptionStatusSelectionProvider),
      ),
      vsync: this,
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(movieSubscriptionStatusSelectionProvider, (_, next) {
      final selectedIndex = _indexOf(next);
      if (_tabController.index != selectedIndex) {
        _tabController.index = selectedIndex;
      }
    });
    final counts =
        ref.watch(movieSubscriptionStatusCountsProvider).value ??
        MovieSubscriptionStatusCountsDto.empty;

    return AppTabBar(
      key: const Key('movie-subscriptions-status-tabs'),
      controller: _tabController,
      onTap: (index) => ref
          .read(movieSubscriptionStatusSelectionProvider.notifier)
          .select(kMovieSubscriptionStatusTabs[index]),
      tabs: <Widget>[
        for (final status in kMovieSubscriptionStatusTabs)
          _StatusTab(status: status, count: counts.countOf(status)),
      ],
    );
  }
}

class _StatusTab extends StatelessWidget {
  const _StatusTab({required this.status, required this.count});

  final MovieSubscriptionStatus? status;
  final int count;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final highlight = count > 0 && _needsAttention(status);
    return Tab(
      key: Key('movie-subscriptions-status-tab-${status?.apiValue ?? 'all'}'),
      child: Text.rich(
        TextSpan(
          children: <InlineSpan>[
            TextSpan(text: _labelOf(l10n, status)),
            TextSpan(
              text: '  $count',
              style: TextStyle(
                color: highlight
                    ? context.appTextPalette.warning
                    : context.appTextPalette.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
