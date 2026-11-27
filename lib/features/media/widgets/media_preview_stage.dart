import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/interaction/app_interactive_surface.dart';
import 'package:sakuramedia/widgets/base/media/images/app_image_fullscreen.dart';
import 'package:sakuramedia/widgets/base/media/images/masked_image.dart';

/// 媒体封面居中的播放入口。
///
/// 作为 [Stack] 的子节点使用；点击只命中圆形图标区域，其他位置仍交给封面自身处理。
class MediaCenterPlayButton extends StatelessWidget {
  const MediaCenterPlayButton({super.key, required this.onTap, this.buttonKey});

  final VoidCallback onTap;
  final Key? buttonKey;

  @override
  Widget build(BuildContext context) {
    final iconSize = context.appComponentTokens.iconSize4xl;
    final padding = context.appSpacing.xs;
    final diameter = iconSize + padding * 2;

    return Positioned.fill(
      child: Center(
        child: SizedBox.square(
          dimension: diameter,
          child: ClipOval(
            child: AppInteractiveSurface(
              key: buttonKey,
              onTap: onTap,
              child: Padding(
                padding: EdgeInsets.all(padding),
                child: Icon(
                  Icons.play_circle_outline_rounded,
                  size: iconSize,
                  color: Colors.white.withValues(alpha: 0.92),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 预览弹层顶部的沉浸式纯黑图片舞台，支持移动端捏合全屏和叠加居中播放键。
class PreviewImageStage extends StatelessWidget {
  const PreviewImageStage({
    super.key,
    this.stageKey,
    required this.imageUrl,
    required this.height,
    this.overlayChild,
    this.enablePinchToFullscreen = false,
    this.fullscreenImageKey,
  });

  final Key? stageKey;
  final String imageUrl;
  final double height;
  final Widget? overlayChild;
  final bool enablePinchToFullscreen;
  final Key? fullscreenImageKey;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      key: stageKey,
      width: double.infinity,
      height: height,
      child: ColoredBox(
        color: Colors.black,
        child: Stack(
          children: [
            Positioned.fill(
              child: Center(
                child: AppPinchToFullscreenImage(
                  enabled: enablePinchToFullscreen,
                  url: imageUrl,
                  fit: BoxFit.contain,
                  fullscreenImageKey: fullscreenImageKey,
                  child: MaskedImage(url: imageUrl, fit: BoxFit.contain),
                ),
              ),
            ),
            ?overlayChild,
          ],
        ),
      ),
    );
  }
}
