import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_icon_button.dart';
import 'package:sakuramedia/widgets/base/forms/app_text_field.dart';
import 'package:sakuramedia/widgets/base/l10n/app_l10n.dart';
import 'package:sakuramedia/widgets/base/layout/surface/app_surface_style.dart';

/// 页面内和顶栏玻璃搜索框共用的 [AppTextField] 外壳。
///
/// 调用方保留各自的尺寸、焦点和前后缀语义；玻璃质感、字体、高对比度和
/// 动效统一由 [AppTextField] 提供。
Widget buildAppGlassSearchField({
  Key? key,
  required BuildContext context,
  required TextEditingController controller,
  required String placeholder,
  required double height,
  FocusNode? focusNode,
  Widget? prefixIcon,
  Widget? suffixIcon,
  ValueChanged<String>? onChanged,
  ValueChanged<String>? onSubmitted,
  AppGlassTone glassTone = AppGlassTone.standard,
}) {
  return AppTextField(
    fieldKey: key,
    controller: controller,
    focusNode: focusNode,
    hintText: placeholder,
    prefix: prefixIcon,
    suffix: suffixIcon,
    textInputAction: TextInputAction.search,
    onChanged: onChanged,
    onFieldSubmitted: onSubmitted,
    height: height,
    contentPadding: EdgeInsets.symmetric(horizontal: context.appSpacing.md),
    borderRadius: BorderRadius.circular(height / 2),
    glassTone: glassTone,
  );
}

/// 页面内使用的液态玻璃搜索框。
///
/// 与顶栏搜索框共用输入面玻璃配方，但保持页面级尺寸和清空交互；
/// 业务页面只负责筛选策略，输入框本身不持有筛选状态。
class AppGlassSearchField extends StatelessWidget {
  const AppGlassSearchField({
    super.key,
    required this.controller,
    required this.hintText,
    this.fieldKey,
    this.clearKey,
    this.focusNode,
    this.onChanged,
  });

  final TextEditingController controller;
  final String hintText;
  final Key? fieldKey;
  final Key? clearKey;
  final FocusNode? focusNode;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = appL10n(context);

    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        return buildAppGlassSearchField(
          key: fieldKey,
          context: context,
          controller: controller,
          focusNode: focusNode,
          placeholder: hintText,
          height: 40,
          prefixIcon: Icon(
            Icons.search_rounded,
            size: context.appComponentTokens.iconSizeSm,
            color: context.appTextPalette.secondary,
          ),
          suffixIcon: value.text.isEmpty
              ? null
              : AppIconButton(
                  key: clearKey,
                  tooltip: l10n.baseClearSearch,
                  semanticLabel: l10n.baseClearSearch,
                  size: AppIconButtonSize.compact,
                  iconColor: context.appTextPalette.secondary,
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () {
                    controller.clear();
                    onChanged?.call('');
                  },
                ),
          onChanged: onChanged,
        );
      },
    );
  }
}
