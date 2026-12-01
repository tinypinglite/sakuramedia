import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/movies/providers/tag_selection_provider.dart';
import 'package:sakuramedia/features/movies/widgets/tag_selector_panel.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/widgets/base/actions/app_glass_icon_button.dart';
import 'package:sakuramedia/widgets/base/navigation/app_glass_list_header.dart';
import 'package:sakuramedia/widgets/base/navigation/app_mobile_filter_drawer_scaffold.dart';
import 'package:sakuramedia/widgets/base/overlays/app_bottom_drawer.dart';
import 'package:sakuramedia/widgets/base/overlays/app_glass_filter_popover.dart';

/// 女优详情作品区的独立标签筛选入口。
class ActorTagFilterMenuButton extends ConsumerWidget {
  const ActorTagFilterMenuButton({
    super.key,
    required this.actorId,
    this.useDrawer = false,
    this.glassGrouped = false,
  });

  final int actorId;
  final bool useDrawer;
  final bool glassGrouped;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);

    final scope = TagSelectionScope.actor(actorId: actorId);
    const panelConfig = TagSelectorConfig(
      showSearch: false,
      showCloudHeader: false,
    );

    if (useDrawer) {
      return AppGlassIconButton(
        tooltip: l10n.widgetTagSelectorTitle,
        icon: Icons.sell_outlined,
        onPressed: () => showAppBottomDrawer<void>(
          context: context,
          maxHeightFactor: 0.6,
          builder: (sheetContext) => AppMobileFilterDrawerScaffold(
            child: TagSelectorPanel(scope: scope, config: panelConfig),
          ),
        ),
      );
    }

    final selection = ref.watch(tagSelectionProvider(scope));
    final label = selection.hasSelection
        ? l10n.actorTagFilterLabel(selection.selectedCount)
        : l10n.widgetTagFilterTitle;
    return AppGlassFilterPopover(
      scrollable: true,
      showResetFooter: false,
      triggerBuilder: (context, toggle) {
        final trigger = AppGlassHeaderButton(
          icon: Icons.sell_outlined,
          label: label,
          trailingIcon: Icons.expand_more_rounded,
          tooltip: l10n.widgetTagSelectorTitle,
          onTap: toggle,
        );
        return glassGrouped
            ? trigger
            : AppGlassHeaderGroup(children: <Widget>[trigger]);
      },
      panelBuilder: (context) =>
          TagSelectorPanel(scope: scope, config: panelConfig),
    );
  }
}
