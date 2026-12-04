import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/movies/providers/tag_selection_provider.dart';
import 'package:sakuramedia/features/movies/widgets/tag_selector_panel.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/widgets/base/actions/app_glass_icon_button.dart';
import 'package:sakuramedia/widgets/base/navigation/app_mobile_filter_drawer_scaffold.dart';
import 'package:sakuramedia/widgets/base/overlays/app_bottom_drawer.dart';

/// 移动端女优详情作品区的独立标签筛选入口。
class ActorTagFilterMenuButton extends StatelessWidget {
  const ActorTagFilterMenuButton({super.key, required this.actorId});

  final int actorId;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scope = TagSelectionScope.actor(actorId: actorId);
    const panelConfig = TagSelectorConfig(
      showSearch: false,
      showCloudHeader: false,
    );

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
}
