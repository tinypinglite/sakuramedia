import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/widgets/base/navigation/app_glass_list_header.dart';
import 'package:sakuramedia/widgets/base/overlays/app_glass_popover.dart';

/// 桌面筛选弹层的唯一高层入口。
///
/// 标准列表只需要提供 trigger 文案、计数信息和面板内容；图片搜索、标签筛选
/// 这类特殊入口可以覆盖 [triggerBuilder] / [footerBuilder]。
class AppGlassFilterPopover extends StatelessWidget {
  const AppGlassFilterPopover({
    super.key,
    required this.panelBuilder,
    this.label,
    this.tooltip,
    this.info = const <Widget>[],
    this.isDefault = true,
    this.onReset,
    this.showResetFooter = true,
    this.footerBuilder,
    this.triggerBuilder,
    this.onOpened,
    this.scrollable = false,
    this.enabled = true,
    this.width,
  }) : assert(
         triggerBuilder != null || label != null,
         'AppGlassFilterPopover needs a label or triggerBuilder',
       );

  final WidgetBuilder panelBuilder;
  final String? label;
  final String? tooltip;
  final List<Widget> info;
  final bool isDefault;
  final VoidCallback? onReset;
  final bool showResetFooter;
  final Widget Function(BuildContext context, VoidCallback close)?
  footerBuilder;
  final Widget Function(BuildContext context, VoidCallback toggle)?
  triggerBuilder;
  final VoidCallback? onOpened;
  final bool scrollable;
  final bool enabled;
  final double? width;

  @override
  Widget build(BuildContext context) {
    return AppGlassPopover(
      scrollable: scrollable,
      width: width,
      onOpened: onOpened,
      triggerBuilder:
          triggerBuilder ??
          (context, toggle) => AppGlassFilterGroup(
            label: label!,
            tooltip: tooltip,
            onTap: enabled ? toggle : () {},
            info: info,
          ),
      footerBuilder:
          footerBuilder ??
          (showResetFooter
              ? (context, close) =>
                    AppGlassFilterFooter(isDefault: isDefault, onReset: onReset)
              : null),
      contentBuilder: (context, close) => panelBuilder(context),
    );
  }
}
