import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/layout/keep_alive_page.dart';
import 'package:sakuramedia/widgets/base/navigation/app_tab_bar.dart';

/// 首页域共享顶栏标签页壳：统一管理双端 TabBar、移动端全幅滑动与非当前页 TickerMode 隔离。
class HomeTopTabScaffold extends StatelessWidget {
  const HomeTopTabScaffold({
    super.key,
    required this.mobile,
    required this.controller,
    required this.selectedIndex,
    required this.tabs,
    required this.children,
    this.mobileLeading,
    this.mobileTrailing,
  });

  final bool mobile;
  final TabController controller;
  final int selectedIndex;
  final List<Widget> tabs;
  final List<Widget> children;
  final Widget? mobileLeading;
  final Widget? mobileTrailing;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    final ancestorTickersEnabled = TickerMode.valuesOf(context).enabled;

    // 双端统一把非当前标签的 TickerMode 置为 false，防止保活页互相抢占刷新或离屏自动翻页。
    final tabViews = <Widget>[
      for (var index = 0; index < children.length; index++)
        AppKeepAlive(
          child: TickerMode(
            enabled: ancestorTickersEnabled && selectedIndex == index,
            child: mobile
                ? Padding(
                    padding: AppPageInsets.compactHorizontal,
                    child: children[index],
                  )
                : children[index],
          ),
        ),
    ];

    final tabBar = AppTabBar(
      variant: mobile ? AppTabBarVariant.mobileTop : AppTabBarVariant.desktop,
      controller: controller,
      tabs: tabs,
    );

    if (!mobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          tabBar,
          SizedBox(height: spacing.lg),
          Expanded(
            child: TabBarView(controller: controller, children: tabViews),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: EdgeInsets.only(top: spacing.xs, bottom: spacing.sm),
          child: SizedBox(
            height: context.appComponentTokens.mobileTopTabHeight,
            child: mobileLeading == null && mobileTrailing == null
                ? tabBar
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      if (mobileLeading != null) ...<Widget>[
                        Center(child: mobileLeading),
                        SizedBox(width: spacing.xs),
                      ],
                      Expanded(child: tabBar),
                      if (mobileTrailing != null) ...<Widget>[
                        SizedBox(width: spacing.xs),
                        Center(child: mobileTrailing),
                      ],
                    ],
                  ),
          ),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final viewportWidth =
                  constraints.maxWidth +
                  AppPageInsets.compactHorizontal.horizontal;
              return OverflowBox(
                minWidth: viewportWidth,
                maxWidth: viewportWidth,
                child: TabBarView(controller: controller, children: tabViews),
              );
            },
          ),
        ),
      ],
    );
  }
}
