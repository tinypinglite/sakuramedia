import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_glass_icon_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_inline_error_banner.dart';
import 'package:sakuramedia/widgets/base/navigation/app_glass_list_header.dart';
import 'package:sakuramedia/widgets/base/navigation/app_mobile_filter_drawer_scaffold.dart';
import 'package:sakuramedia/widgets/base/navigation/app_mobile_list_header.dart';
import 'package:sakuramedia/widgets/base/overlays/app_bottom_drawer.dart';
import 'package:sakuramedia/widgets/base/overlays/app_glass_filter_popover.dart';

/// 媒体分组列表（重复媒体 / 多版本影片）共享的双端过滤与批量操作头。
class MediaGroupFilterHeader extends StatelessWidget {
  const MediaGroupFilterHeader({
    super.key,
    required this.mobile,
    required this.totalLabel,
    required this.filterLabel,
    required this.isFilterActive,
    required this.filterPanelBuilder,
    required this.filterFooterBuilder,
    required this.onSelect,
    required this.onRefresh,
    required this.isRefreshing,
    this.filterTooltip,
    this.refreshLabel,
    this.refreshError,
  });

  final bool mobile;
  final String totalLabel;
  final String filterLabel;
  final String? filterTooltip;
  final bool isFilterActive;
  final WidgetBuilder filterPanelBuilder;
  final WidgetBuilder filterFooterBuilder;
  final VoidCallback? onSelect;
  final Future<void> Function() onRefresh;
  final bool isRefreshing;
  final String? refreshLabel;
  final String? refreshError;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final effectiveRefreshLabel = refreshLabel ?? l10n.commonRefresh;
    final header = mobile
        ? AppMobileListHeader(
            leading: AppMobileHeaderText(countLabel: totalLabel),
            actions: <Widget>[
              AppGlassFilterIconButton(
                summary: filterLabel,
                isActive: isFilterActive,
                onPressed: () => showAppBottomDrawer(
                  context: context,
                  maxHeightFactor: 0.8,
                  builder: (drawerContext) => AppMobileFilterDrawerScaffold(
                    footer: filterFooterBuilder(drawerContext),
                    child: filterPanelBuilder(drawerContext),
                  ),
                ),
              ),
              AppGlassIconButton(
                tooltip: l10n.baseSelect,
                icon: Icons.check_circle_outline,
                onPressed: onSelect,
              ),
              AppGlassIconButton(
                tooltip: effectiveRefreshLabel,
                icon: Icons.refresh_rounded,
                onPressed: isRefreshing ? null : onRefresh,
              ),
            ],
          )
        : AppGlassListHeader(
            leading: AppGlassFilterPopover(
              footerBuilder: (popoverContext, close) =>
                  filterFooterBuilder(popoverContext),
              label: filterLabel,
              tooltip: filterTooltip,
              info: <Widget>[AppGlassHeaderText(label: totalLabel)],
              panelBuilder: filterPanelBuilder,
            ),
            trailing: AppGlassHeaderGroup(
              children: <Widget>[
                AppGlassHeaderButton(
                  icon: Icons.check_circle_outline,
                  label: l10n.baseSelect,
                  enabled: onSelect != null,
                  onTap: onSelect ?? () {},
                ),
                AppGlassHeaderButton(
                  icon: Icons.refresh_rounded,
                  label: effectiveRefreshLabel,
                  enabled: !isRefreshing,
                  onTap: isRefreshing ? () {} : onRefresh,
                ),
              ],
            ),
          );

    if (refreshError == null) return header;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        header,
        Padding(
          padding: EdgeInsets.only(top: context.appSpacing.sm),
          child: AppInlineErrorBanner(
            message: refreshError!,
            onRetry: onRefresh,
          ),
        ),
      ],
    );
  }
}
