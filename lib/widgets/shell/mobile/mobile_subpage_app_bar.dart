import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/navigation/app_back_button.dart';

/// 移动子页导航栏：非沉浸子页固定透明栏与标题，沉浸子页悬浮返回键并支持淡出。
class AppMobileSubpageAppBar extends StatelessWidget
    implements PreferredSizeWidget {
  const AppMobileSubpageAppBar({
    super.key,
    required this.title,
    required this.titleOverride,
    required this.onBack,
    this.immersive = false,
    this.autoHide = false,
    this.hidden = false,
    this.animationDuration = const Duration(milliseconds: 180),
  });

  final String title;
  final ValueListenable<String?> titleOverride;
  final VoidCallback onBack;

  /// 沉浸详情：透明底 + 返回栏悬浮在内容之上（影片详情用）。
  final bool immersive;

  /// 沉浸子页是否随滚动淡出悬浮返回栏；非沉浸子页始终常驻。
  final bool autoHide;

  /// [autoHide] 为 true 且处于沉浸模式时，当前是否已滚离顶部。
  final bool hidden;
  final Duration animationDuration;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    final useAutoHide = autoHide && immersive;
    final appBar = _buildAppBar(context);
    if (!useAutoHide) {
      return appBar;
    }
    return _AutoHideOverlayAppBar(
      hidden: hidden,
      duration: animationDuration,
      child: appBar,
    );
  }

  AppBar _buildAppBar(BuildContext context) {
    return AppBar(
      key: const Key('mobile-subpage-topbar'),
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      flexibleSpace: immersive
          ? DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    context.appColors.mediaOverlayStrong.withValues(
                      alpha: 0.55,
                    ),
                    context.appColors.mediaOverlayStrong.withValues(alpha: 0),
                  ],
                ),
              ),
              child: const SizedBox.expand(),
            )
          : null,
      leadingWidth: context.appComponentTokens.mobileSubpageLeadingWidth,
      titleSpacing: 0, // 默认 16
      leading: Padding(
        padding: EdgeInsets.only(left: context.appSpacing.sm),
        child: Center(
          child: AppBackButton(
            key: const Key('mobile-subpage-back-button'),
            variant: AppBackButtonVariant.glass,
            size: AppBackButtonSize.touch,
            onPressed: onBack,
          ),
        ),
      ),
      title: immersive
          // 沉浸页不占标题位：封面直通状态栏，顶栏只留返回键和渐变。
          ? null
          : ValueListenableBuilder<String?>(
              valueListenable: titleOverride,
              builder: (context, override, _) {
                final resolved =
                    (override != null && override.trim().isNotEmpty)
                    ? override
                    : title;
                return Text(
                  resolved,
                  key: const Key('mobile-subpage-title'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.appText.subtitle,
                );
              },
            ),
    );
  }
}

/// 沉浸子页的悬浮返回栏：滚离顶部时淡出，正文保持全幅铺底不位移。
///
/// 沉浸页的 AppBar 是叠在内容上的，因此不能用高度动画——高度归零不会
/// 让内容上移，反而会闪一次布局。淡出期间仍保留 preferredSize，隐藏后
/// 屏蔽命中和语义，避免透明返回键被点到或读屏读到。
class _AutoHideOverlayAppBar extends StatelessWidget
    implements PreferredSizeWidget {
  const _AutoHideOverlayAppBar({
    required this.hidden,
    required this.duration,
    required this.child,
  });

  final bool hidden;
  final Duration duration;

  /// 必须是 [AppBar]：它自身携带状态栏高度和工具栏高度。
  final AppBar child;

  @override
  Size get preferredSize => child.preferredSize;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      ignoring: hidden,
      child: ExcludeSemantics(
        excluding: hidden,
        child: AnimatedOpacity(
          opacity: hidden ? 0 : 1,
          duration: duration,
          curve: Curves.easeOutCubic,
          child: child,
        ),
      ),
    );
  }
}
