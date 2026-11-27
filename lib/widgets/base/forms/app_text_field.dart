import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart' as cupertino;
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/layout/glass/app_glass_surface.dart';
import 'package:sakuramedia/widgets/base/layout/glass/app_glass_types.dart';
import 'package:sakuramedia/widgets/base/layout/surface/app_surface_style.dart';

/// 统一的液态玻璃文本输入基座。
///
/// 用 [FormField] 保留 Material 表单的校验和 autovalidate 语义，输入面本身
/// 复用了统一表面原语 [AppGlassSurface]（自动区分液态玻璃与扁平模式）和
/// Cupertino 文本输入行为，不绘制额外焦点环。label / helper / error 留在
/// 表面外侧，避免错误和长说明把输入框撑成内容卡片。
/// 正常输入走 `input` role；顶栏等已有玻璃容器上的输入传
/// [AppGlassTone.toolbar] 走 `toolbarInput`。
class AppTextField extends StatefulWidget {
  const AppTextField({
    super.key,
    this.fieldKey,
    this.controller,
    this.focusNode,
    this.hintText,
    this.label,
    this.helperText,
    this.prefix,
    this.suffix,
    this.tightSuffix = false,
    this.obscureText = false,
    this.enabled = true,
    this.validator,
    this.keyboardType,
    this.inputFormatters,
    this.onTapOutside,
    this.textInputAction,
    this.onFieldSubmitted,
    this.onChanged,
    this.autovalidateMode,
    this.maxLines = 1,
    this.minLines,
    this.isDense = true,
    this.contentPadding,
    this.borderRadius,
    this.style,
    this.height,
    this.glassTone = AppGlassTone.standard,
  });

  final Key? fieldKey;

  final TextEditingController? controller;
  final FocusNode? focusNode;
  final String? hintText;
  final String? label;
  final String? helperText;
  final Widget? prefix;
  final Widget? suffix;
  final bool tightSuffix;
  final bool obscureText;
  final bool enabled;
  final FormFieldValidator<String>? validator;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final TapRegionCallback? onTapOutside;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onFieldSubmitted;
  final ValueChanged<String>? onChanged;
  final AutovalidateMode? autovalidateMode;
  final int? maxLines;
  final int? minLines;
  final bool isDense;

  /// 覆盖默认内容内边距；用于塞进固定高度顶栏等紧凑场景。
  final EdgeInsetsGeometry? contentPadding;

  /// 覆盖默认圆角；映射到液态玻璃形状。
  final BorderRadius? borderRadius;

  /// 覆盖默认正文样式（默认 `context.appText.body`）。
  /// 用于 JSON / 代码等需要等宽字体的编辑区。
  final TextStyle? style;

  /// 固定输入面的高度；为空时沿用多行内容自适应高度。
  final double? height;

  /// 顶栏等已有玻璃容器上的输入使用 [AppGlassTone.toolbar]。
  final AppGlassTone glassTone;

  @override
  State<AppTextField> createState() => _AppTextFieldState();
}

class _AppTextFieldState extends State<AppTextField> {
  final GlobalKey<FormFieldState<String>> _formFieldKey =
      GlobalKey<FormFieldState<String>>();

  late TextEditingController _effectiveController;
  bool _ownsController = false;

  @override
  void initState() {
    super.initState();
    _attachController();
  }

  @override
  void didUpdateWidget(covariant AppTextField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller == widget.controller) {
      return;
    }
    _detachController();
    _attachController();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _syncFormValue();
      }
    });
  }

  @override
  void dispose() {
    _detachController();
    super.dispose();
  }

  void _attachController() {
    if (widget.controller == null) {
      _effectiveController = TextEditingController();
      _ownsController = true;
    } else {
      _effectiveController = widget.controller!;
      _ownsController = false;
    }
    _effectiveController.addListener(_syncFormValue);
  }

  void _detachController() {
    _effectiveController.removeListener(_syncFormValue);
    if (_ownsController) {
      _effectiveController.dispose();
    }
  }

  void _syncFormValue() {
    final field = _formFieldKey.currentState;
    if (field == null || field.value == _effectiveController.text) {
      return;
    }
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _syncFormValue();
        }
      });
      return;
    }
    field.didChange(_effectiveController.text);
  }

  @override
  Widget build(BuildContext context) {
    final formTokens = context.appFormTokens;
    final highContrast = MediaQuery.maybeHighContrastOf(context) ?? false;
    final flat = AppSurfaceStyleScope.of(context) == AppSurfaceStyle.flat;
    final inheritedFontFamily = context.appText.fontFamily;
    final borderRadius = widget.borderRadius ?? context.appRadius.smBorder;
    final textStyle = (widget.style ?? context.appText.body).copyWith(
      fontFamily: widget.style?.fontFamily ?? inheritedFontFamily,
    );
    final placeholderStyle = context.appText.bodyMuted.copyWith(
      fontFamily: inheritedFontFamily,
    );
    final padding =
        widget.contentPadding ??
        EdgeInsets.symmetric(
          horizontal: formTokens.fieldHorizontalPadding,
          vertical:
              formTokens.fieldVerticalPadding +
              (widget.isDense ? 0 : context.appSpacing.xs),
        );
    final iconSpacing = widget.tightSuffix
        ? context.appSpacing.xs
        : context.appSpacing.sm;
    final maxLines = widget.obscureText ? 1 : (widget.maxLines ?? 1);
    final minLines = widget.obscureText ? null : widget.minLines;
    final role = widget.glassTone == AppGlassTone.toolbar
        ? AppGlassRole.toolbarInput
        : AppGlassRole.input;

    return FormField<String>(
      key: _formFieldKey,
      initialValue: _effectiveController.text,
      enabled: widget.enabled,
      validator: widget.validator,
      autovalidateMode: widget.autovalidateMode ?? AutovalidateMode.disabled,
      builder: (field) {
        final inputRow = Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            if (widget.prefix != null) ...<Widget>[
              widget.prefix!,
              SizedBox(width: iconSpacing),
            ],
            Expanded(
              child: cupertino.CupertinoTextField(
                controller: _effectiveController,
                focusNode: widget.focusNode,
                placeholder: widget.hintText,
                placeholderStyle: placeholderStyle,
                style: textStyle,
                padding: EdgeInsets.zero,
                decoration: null,
                cursorColor: Theme.of(context).colorScheme.primary,
                obscureText: widget.obscureText,
                keyboardType: widget.keyboardType,
                textInputAction: widget.textInputAction,
                maxLines: maxLines,
                minLines: minLines,
                enabled: widget.enabled,
                readOnly: !widget.enabled,
                inputFormatters: widget.inputFormatters,
                onChanged: (value) {
                  field.didChange(value);
                  widget.onChanged?.call(value);
                },
                onSubmitted: widget.onFieldSubmitted,
                onTapOutside:
                    widget.onTapOutside ??
                    (event) => FocusManager.instance.primaryFocus?.unfocus(),
              ),
            ),
            if (widget.suffix != null) ...<Widget>[
              SizedBox(width: iconSpacing),
              widget.suffix!,
            ],
          ],
        );

        final Widget body;
        if (widget.height != null) {
          final resolvedPadding = padding.resolve(Directionality.of(context));
          body = SizedBox(
            height: widget.height,
            child: Padding(
              padding: EdgeInsets.only(
                left: resolvedPadding.left,
                right: resolvedPadding.right,
              ),
              child: Align(alignment: Alignment.center, child: inputRow),
            ),
          );
        } else {
          body = Padding(padding: padding, child: inputRow);
        }

        Widget glassField = AppGlassSurface(
          key: widget.fieldKey,
          role: role,
          height: widget.height,
          borderRadius: borderRadius,
          child: body,
        );
        if (!flat && !highContrast) {
          final dark = Theme.of(context).brightness == Brightness.dark;
          glassField = CustomPaint(
            foregroundPainter: _AppGlassInputRimPainter(
              radius: borderRadius,
              topColor: context.appColors.highlight.withValues(
                alpha: dark ? 0.22 : 0.55,
              ),
              sideColor: dark
                  ? context.appColors.highlight.withValues(alpha: 0.08)
                  : context.appColors.mediaOverlayStrong.withValues(
                      alpha: 0.035,
                    ),
              bottomColor: context.appColors.mediaOverlayStrong.withValues(
                alpha: dark ? 0.40 : 0.06,
              ),
            ),
            child: glassField,
          );
        }
        if (!widget.enabled) {
          glassField = Semantics(
            container: true,
            textField: true,
            enabled: false,
            readOnly: true,
            label: widget.label ?? widget.hintText,
            value: _effectiveController.text,
            child: ExcludeSemantics(
              child: ExcludeFocus(
                child: IgnorePointer(
                  child: Opacity(opacity: 0.55, child: glassField),
                ),
              ),
            ),
          );
        }
        if (highContrast) {
          glassField = DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              borderRadius: borderRadius,
              border: Border.all(color: Theme.of(context).colorScheme.outline),
            ),
            child: glassField,
          );
        }
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (widget.label != null && widget.label!.isNotEmpty) ...[
              Text(
                widget.label!,
                softWrap: true,
                style: context.appText.caption,
              ),
              SizedBox(height: formTokens.labelGap),
            ],
            glassField,
            if (field.hasError) ...[
              SizedBox(height: context.appSpacing.xs),
              Semantics(
                liveRegion: true,
                child: Text(
                  field.errorText!,
                  softWrap: true,
                  maxLines: 10,
                  style: context.appText.captionError,
                ),
              ),
            ] else if (widget.helperText != null &&
                widget.helperText!.isNotEmpty) ...[
              SizedBox(height: context.appSpacing.xs),
              Text(
                widget.helperText!,
                softWrap: true,
                maxLines: 10,
                style: context.appText.captionMuted,
              ),
            ],
          ],
        );
      },
    );
  }
}

class _AppGlassInputRimPainter extends CustomPainter {
  const _AppGlassInputRimPainter({
    required this.radius,
    required this.topColor,
    required this.sideColor,
    required this.bottomColor,
  });

  final BorderRadius radius;
  final Color topColor;
  final Color sideColor;
  final Color bottomColor;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = radius.toRRect(rect).deflate(0.5);
    final shader = SweepGradient(
      center: Alignment.topCenter,
      startAngle: -math.pi / 2,
      endAngle: 3 * math.pi / 2,
      colors: <Color>[
        topColor,
        sideColor,
        sideColor,
        bottomColor,
        sideColor,
        sideColor,
        topColor,
      ],
      stops: const <double>[0, 0.18, 0.42, 0.5, 0.58, 0.82, 1],
    ).createShader(rect);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..shader = shader;
    canvas.drawRRect(rrect, paint);
  }

  @override
  bool shouldRepaint(_AppGlassInputRimPainter oldDelegate) {
    return oldDelegate.radius != radius ||
        oldDelegate.topColor != topColor ||
        oldDelegate.sideColor != sideColor ||
        oldDelegate.bottomColor != bottomColor;
  }
}
