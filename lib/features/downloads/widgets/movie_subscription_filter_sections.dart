import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/downloads/providers/movie_subscription_manager_provider.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_icon_button.dart';
import 'package:sakuramedia/widgets/base/forms/app_text_field.dart';
import 'package:sakuramedia/widgets/base/navigation/app_mobile_filter_drawer_scaffold.dart';
import 'package:sakuramedia/widgets/base/overlays/app_bottom_drawer.dart';

/// 订阅管理列表筛选面板内容（桌面浮层与移动抽屉共用）。
class MovieSubscriptionFilterSectionGroup extends StatefulWidget {
  const MovieSubscriptionFilterSectionGroup({
    super.key,
    required this.filterState,
    required this.onChanged,
  });

  final MovieSubscriptionFilterState filterState;
  final ValueChanged<MovieSubscriptionFilterState> onChanged;

  @override
  State<MovieSubscriptionFilterSectionGroup> createState() =>
      _MovieSubscriptionFilterSectionGroupState();
}

class _MovieSubscriptionFilterSectionGroupState
    extends State<MovieSubscriptionFilterSectionGroup> {
  late final TextEditingController _searchController;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(text: widget.filterState.search);
  }

  @override
  void didUpdateWidget(
    covariant MovieSubscriptionFilterSectionGroup oldWidget,
  ) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.filterState.search != widget.filterState.search &&
        _searchController.text != widget.filterState.search) {
      _searchController.text = widget.filterState.search;
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _submitSearch(String raw) {
    final next = widget.filterState.copyWith(search: raw.trim());
    if (next != widget.filterState) widget.onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppTextField(
          fieldKey: const Key('movie-subscriptions-filter-search-field'),
          controller: _searchController,
          label: l10n.subscriptionFilterSearchLabel,
          hintText: l10n.subscriptionFilterSearchHint,
          textInputAction: TextInputAction.search,
          prefix: Icon(
            Icons.search_rounded,
            size: context.appComponentTokens.iconSizeXs,
            color: context.appTextPalette.muted,
          ),
          suffix: widget.filterState.hasSearch
              ? AppIconButton(
                  key: const Key(
                    'movie-subscriptions-filter-search-clear-button',
                  ),
                  icon: const Icon(Icons.close_rounded),
                  size: AppIconButtonSize.mini,
                  tooltip: l10n.subscriptionFilterSearchClearTooltip,
                  onPressed: () => _submitSearch(''),
                )
              : null,
          tightSuffix: true,
          onFieldSubmitted: _submitSearch,
        ),
      ],
    );
  }
}

/// 移动端订阅筛选底部抽屉。
Future<void> showMovieSubscriptionFilterDrawer(
  BuildContext context, {
  required MovieSubscriptionFilterState filter,
  required ValueChanged<MovieSubscriptionFilterState> onChanged,
}) {
  return showAppBottomDrawer<void>(
    context: context,
    drawerKey: const Key('movie-subscriptions-filter-drawer'),
    maxHeightFactor: 0.6,
    builder: (_) => AppMobileFilterDrawer<MovieSubscriptionFilterState>(
      current: filter,
      initial: filter.resetPanel(),
      isDefault: (value) => value.isPanelDefault,
      onChanged: onChanged,
      scrollViewKey: const Key('movie-subscriptions-filter-scroll-view'),
      contentBuilder: (context, local, onApply) =>
          MovieSubscriptionFilterSectionGroup(
            filterState: local,
            onChanged: onApply,
          ),
    ),
  );
}
