import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/theme.dart';

/// 封面底部的观看进度条；画在卡片最底边，不参与点击。
class AppCoverProgressBar extends StatelessWidget {
  const AppCoverProgressBar({super.key, required this.ratio, this.height});

  final double ratio;

  /// 进度条高度；默认取 [AppComponentTokens.coverProgressBarHeight]。
  final double? height;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final trackColor = context.appTextPalette.onMedia.withValues(alpha: 0.28);
    // 进度条压在深色底部遮罩上：浅色主题用 inversePrimary、深色主题用 primary，
    // 保证各套品牌色在暗底上都清晰可辨。
    final fillColor = theme.brightness == Brightness.dark
        ? theme.colorScheme.primary
        : theme.colorScheme.inversePrimary;
    return IgnorePointer(
      child: SizedBox(
        height: height ?? context.appComponentTokens.coverProgressBarHeight,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(color: trackColor),
            Align(
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: ratio.clamp(0, 1),
                // ColoredBox 无 child 时按 constraints.smallest 取尺寸；
                // 不给 heightFactor 会把高度压成 0。
                heightFactor: 1,
                child: ColoredBox(color: fillColor),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
