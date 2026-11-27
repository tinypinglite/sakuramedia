import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/layout/surface/app_surface.dart';

enum AppToastTone { neutral, success, warning, error, info }

class AppGlassToast extends StatelessWidget {
  const AppGlassToast({
    super.key,
    required this.message,
    this.tone = AppToastTone.neutral,
  });

  final String message;
  final AppToastTone tone;

  @override
  Widget build(BuildContext context) {
    final tokens = context.appToastTokens;
    final padding = EdgeInsets.symmetric(
      horizontal: tokens.horizontalPadding,
      vertical: tokens.verticalPadding,
    );

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: tokens.horizontalScreenInset),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: tokens.maxWidth,
          minWidth: tokens.minWidth,
          minHeight: tokens.minHeight,
        ),
        child: AppSurface(
          borderRadius: tokens.borderRadiusValue,
          padding: padding,
          role: AppSurfaceRole.overlay,
          child: _buildContent(context),
        ),
      ),
    );
  }

  Widget _buildContent(BuildContext context) {
    final tokens = context.appToastTokens;
    final textStyle = context.appText.subtitleMid.copyWith(
      fontSize: tokens.textSize,
      height: 1.35,
    );
    final text = Text(
      message,
      textAlign: tone == AppToastTone.neutral
          ? TextAlign.center
          : TextAlign.start,
      style: textStyle,
    );
    final icon = _toneIcon;
    if (icon == null) {
      return ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: tokens.maxWidth - tokens.horizontalPadding * 2,
        ),
        child: text,
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        Icon(
          icon,
          size: context.appComponentTokens.iconSizeSm,
          color: _toneColor(context.appTextPalette),
        ),
        SizedBox(width: context.appSpacing.sm),
        Flexible(child: text),
      ],
    );
  }

  IconData? get _toneIcon {
    return switch (tone) {
      AppToastTone.neutral => null,
      AppToastTone.success => Icons.check_rounded,
      AppToastTone.warning => Icons.warning_amber_rounded,
      AppToastTone.error => Icons.error_outline_rounded,
      AppToastTone.info => Icons.info_outline_rounded,
    };
  }

  Color _toneColor(AppTextPalette palette) {
    return switch (tone) {
      AppToastTone.neutral => palette.primary,
      AppToastTone.success => palette.success,
      AppToastTone.warning => palette.warning,
      AppToastTone.error => palette.error,
      AppToastTone.info => palette.info,
    };
  }
}
