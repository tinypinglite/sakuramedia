import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/settings/data/media_provider_catalog_api.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_icon_button.dart';
import 'package:sakuramedia/widgets/base/forms/app_password_field.dart';
import 'package:sakuramedia/widgets/base/forms/app_text_field.dart';

/// Provider 配置表单的本地控制器。
///
/// 控制器只负责字段输入生命周期和把输入投影为 `provider_config`。它不会
/// 解释配置值，也不会把不存在于 Provider 目录的字段发送给后端。
class ProviderConfigFormController {
  ProviderConfigFormController({
    required this.fields,
    Map<String, dynamic> initialConfig = const <String, dynamic>{},
  }) : controllers = <String, TextEditingController>{
         for (final field in fields)
           field.key: TextEditingController(
             text: _initialText(initialConfig[field.key]),
           ),
       };

  final List<ProviderConfigFieldDto> fields;
  final Map<String, TextEditingController> controllers;

  TextEditingController controllerFor(String key) {
    final controller = controllers[key];
    if (controller == null) {
      throw ArgumentError.value(key, 'key', 'Provider 配置字段不存在');
    }
    return controller;
  }

  /// 创建时读取表单值。
  ///
  /// 空的 required secret 会保留为空字符串，由表单校验或后端返回必填错误；
  /// 只读字段始终不提交。
  Map<String, dynamic> toCreateProviderConfig({
    Set<String> excludedKeys = const <String>{},
  }) {
    return _toProviderConfig(
      omitEmptySecrets: false,
      excludedKeys: excludedKeys,
    );
  }

  /// 编辑时读取表单值。
  ///
  /// 空的 secret 表示「沿用服务端已有值」，因此省略该 key；只读字段始终不
  /// 提交，由后端负责保留原值。
  Map<String, dynamic> toUpdateProviderConfig({
    Set<String> excludedKeys = const <String>{},
  }) {
    return _toProviderConfig(
      omitEmptySecrets: true,
      excludedKeys: excludedKeys,
    );
  }

  Map<String, dynamic> _toProviderConfig({
    required bool omitEmptySecrets,
    required Set<String> excludedKeys,
  }) {
    final result = <String, dynamic>{};
    for (final field in fields) {
      if (field.readOnly || excludedKeys.contains(field.key)) {
        continue;
      }
      final value = controllerFor(field.key).text;
      if (field.isSecret && omitEmptySecrets && value.trim().isEmpty) {
        continue;
      }
      result[field.key] = value;
    }
    return result;
  }

  /// 按「去空白 + 省略未填写的可选空字段」读取表单值，供存储连接与托管媒体库向导复用。
  ///
  /// 编辑模式下：
  /// - 空 secret 始终省略（沿用服务端已有值）；
  /// - 原本有值但被用户清空的非 secret 可选字段仍会带上空串，以便服务端显式清空。
  Map<String, dynamic> toSparseProviderConfig({
    required bool isEditing,
    Set<String> excludedKeys = const <String>{},
    Map<String, dynamic> initialConfig = const <String, dynamic>{},
  }) {
    final result = <String, dynamic>{};
    for (final field in fields) {
      if (field.readOnly || excludedKeys.contains(field.key)) {
        continue;
      }
      final value = controllerFor(field.key).text.trim();
      if (value.isEmpty && field.isSecret && isEditing) {
        continue;
      }
      final initialRaw = initialConfig[field.key];
      final hadInitial = initialRaw != null && '$initialRaw'.trim().isNotEmpty;
      if (value.isNotEmpty || field.required || (isEditing && hadInitial)) {
        result[field.key] = value;
      }
    }
    return result;
  }

  void dispose() {
    for (final controller in controllers.values) {
      controller.dispose();
    }
  }
}

/// 由 Provider 目录驱动的配置字段表单。
///
/// 只映射当前协议中的 `text`、`secret`、`path` 三种输入。创建表单传
/// [isEditing] 为 false，required secret 为空时会校验失败；编辑表单传 true，
/// 空 secret 表示沿用服务端值。
class ProviderConfigFormFields extends StatelessWidget {
  const ProviderConfigFormFields({
    super.key,
    required this.controller,
    this.enabled = true,
    this.autovalidateMode,
    this.isEditing = false,
    this.focusNodes = const <String, FocusNode>{},
    this.fieldSpacing,
    this.excludedKeys = const <String>{},
    this.onlyKeys,
    this.onPickDirectory,
  });

  final ProviderConfigFormController controller;
  final bool enabled;
  final AutovalidateMode? autovalidateMode;
  final bool isEditing;
  final Map<String, FocusNode> focusNodes;
  final double? fieldSpacing;
  final Set<String> excludedKeys;
  final Set<String>? onlyKeys;
  final ValueChanged<ProviderConfigFieldDto>? onPickDirectory;

  @override
  Widget build(BuildContext context) {
    final spacing = fieldSpacing ?? context.appSpacing.lg;
    final editableFields = controller.fields
        .where(
          (field) =>
              !field.readOnly &&
              !excludedKeys.contains(field.key) &&
              (onlyKeys == null || onlyKeys!.contains(field.key)),
        )
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var index = 0; index < editableFields.length; index++) ...[
          if (index > 0) SizedBox(height: spacing),
          _buildField(context, editableFields[index]),
        ],
      ],
    );
  }

  Widget _buildField(BuildContext context, ProviderConfigFieldDto field) {
    final fieldController = controller.controllerFor(field.key);
    final fieldFocusNode = focusNodes[field.key];
    final fieldEnabled = enabled;
    final validator = field.required
        ? (String? value) => _validateRequired(
            field,
            value,
            l10n: AppLocalizations.of(context),
            isEditing: isEditing,
          )
        : null;
    final multiline = field.multiline;

    if (field.isSecret) {
      return AppPasswordField(
        controller: fieldController,
        focusNode: fieldFocusNode,
        label: field.label,
        hintText: field.hint,
        helperText: field.description,
        enabled: fieldEnabled,
        validator: validator,
        autovalidateMode: autovalidateMode,
      );
    }

    final pickDirectory = field.input == ProviderConfigFieldInput.path
        ? onPickDirectory
        : null;
    Widget? suffix;
    if (pickDirectory != null) {
      final l10n = AppLocalizations.of(context);
      final spacing = context.appSpacing;
      final tokens = context.appComponentTokens;
      suffix = ValueListenableBuilder<TextEditingValue>(
        valueListenable: fieldController,
        builder: (context, value, _) {
          final canClear = !field.required && value.text.trim().isNotEmpty;
          return Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (canClear) ...[
                AppIconButton(
                  tooltip: l10n.commonClear,
                  size: AppIconButtonSize.compact,
                  icon: Icon(Icons.close_rounded, size: tokens.iconSizeXs),
                  onPressed: fieldEnabled
                      ? () => fieldController.clear()
                      : null,
                ),
                SizedBox(width: spacing.xs),
              ],
              AppButton(
                label: l10n.directoryPickerTitle,
                variant: AppButtonVariant.tonal,
                size: AppButtonSize.small,
                icon: Icon(Icons.folder_open_outlined, size: tokens.iconSizeXs),
                onPressed: fieldEnabled ? () => pickDirectory(field) : null,
              ),
            ],
          );
        },
      );
    }

    return AppTextField(
      controller: fieldController,
      focusNode: fieldFocusNode,
      label: field.label,
      hintText: field.hint,
      helperText: field.description,
      enabled: fieldEnabled,
      validator: validator,
      autovalidateMode: autovalidateMode,
      maxLines: multiline ? 4 : 1,
      minLines: multiline ? 2 : null,
      keyboardType: multiline ? TextInputType.multiline : TextInputType.text,
      suffix: suffix,
      tightSuffix: suffix != null,
    );
  }
}

String? _validateRequired(
  ProviderConfigFieldDto field,
  String? value, {
  required AppLocalizations l10n,
  required bool isEditing,
}) {
  if (field.isSecret && isEditing) {
    return null;
  }
  if (value == null || value.trim().isEmpty) {
    return l10n.providerConfigFieldRequired(field.label);
  }
  return null;
}

String _initialText(Object? value) {
  return value is String ? value : '';
}
