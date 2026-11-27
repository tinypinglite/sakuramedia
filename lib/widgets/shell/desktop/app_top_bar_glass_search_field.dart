import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_icon_button.dart';
import 'package:sakuramedia/widgets/base/forms/app_glass_search_field.dart';
import 'package:sakuramedia/widgets/base/layout/surface/app_surface_style.dart';

/// 概览页透明顶栏使用的液态玻璃搜索框。
///
/// 使用 `toolbarInput` role：比页面搜索更轻，但仍保留清晰的玻璃井和边缘光。
/// 后缀「文字图搜 / 图片图搜」保持透明，避免在玻璃内部再叠一层玻璃。
class AppTopBarGlassSearchField extends StatelessWidget {
  const AppTopBarGlassSearchField({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.hintText,
    this.onSubmitted,
    this.onImageSearchTap,
    this.onTextImageSearchTap,
  });

  static const double height = 32;

  final TextEditingController controller;
  final FocusNode focusNode;
  final String hintText;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback? onImageSearchTap;
  final VoidCallback? onTextImageSearchTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final showTextImage = onTextImageSearchTap != null;
    final showImageSearch = onImageSearchTap != null;
    final suffix = showImageSearch || showTextImage
        ? Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (showTextImage)
                AppIconButton(
                  tooltip: l10n.widgetSearchTextImageTooltip,
                  semanticLabel: l10n.widgetSearchTextImageTooltip,
                  iconColor: context.appTextPalette.secondary,
                  icon: const Icon(Icons.text_fields_rounded),
                  onPressed: onTextImageSearchTap,
                ),
              if (showImageSearch)
                AppIconButton(
                  tooltip: l10n.widgetSearchImageSearchTooltip,
                  semanticLabel: l10n.widgetSearchImageSearchTooltip,
                  iconColor: context.appTextPalette.secondary,
                  icon: const Icon(Icons.image_search_outlined),
                  onPressed: onImageSearchTap,
                ),
            ],
          )
        : null;

    return buildAppGlassSearchField(
      context: context,
      controller: controller,
      focusNode: focusNode,
      placeholder: hintText,
      height: height,
      suffixIcon: suffix,
      onSubmitted: onSubmitted,
      glassTone: AppGlassTone.toolbar,
    );
  }
}
