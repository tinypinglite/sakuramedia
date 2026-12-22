import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/session/providers/credential_store_provider.dart';
import 'package:sakuramedia/core/session/providers/session_store_provider.dart';
import 'package:sakuramedia/features/auth/widgets/login_visuals.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_icon_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_text_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_inline_error_banner.dart';
import 'package:sakuramedia/widgets/base/forms/app_text_field.dart';
import 'package:sakuramedia/widgets/base/layout/surface/app_surface.dart';

final RegExp _schemePrefixPattern = RegExp(r'^(https?)://');

/// Web 端首次打开且未保存过服务器地址时，默认预填当前页面同源地址。
String resolveInitialLoginBaseUrl({
  required String savedBaseUrl,
  required bool isWeb,
  Uri? baseUri,
}) {
  final trimmed = savedBaseUrl.trim();
  if (trimmed.isNotEmpty || !isWeb) {
    return trimmed;
  }
  final resolved = baseUri ?? Uri.base;
  if ((resolved.scheme == 'http' || resolved.scheme == 'https') &&
      resolved.host.isNotEmpty) {
    return resolved.origin;
  }
  return '';
}

typedef LoginSubmitCallback =
    Future<void> Function({
      required String baseUrl,
      required String username,
      required String password,
    });

/// 登录页共用的服务器地址 / 账号密码表单与错误反馈卡片，通过 [compact] 切换竖排卡与宽屏 Dock 布局。
class LoginFormCard extends ConsumerStatefulWidget {
  const LoginFormCard({
    super.key,
    required this.compact,
    required this.fieldHeight,
    required this.isSubmitting,
    required this.submitError,
    required this.showDeployHelp,
    required this.onSubmit,
    required this.onOpenDeployGuide,
  });

  final bool compact;
  final double fieldHeight;
  final bool isSubmitting;
  final String? submitError;
  final bool showDeployHelp;
  final LoginSubmitCallback onSubmit;
  final VoidCallback onOpenDeployGuide;

  @override
  ConsumerState<LoginFormCard> createState() => _LoginFormCardState();
}

class _LoginFormCardState extends ConsumerState<LoginFormCard> {
  final _formKey = GlobalKey<FormState>();
  final _baseUrlController = TextEditingController();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _baseUrlFocus = FocusNode();
  final _usernameFocus = FocusNode();
  final _passwordFocus = FocusNode();

  bool _isPasswordObscured = true;
  bool _hasAttemptedSubmit = false;
  String _protocol = 'http';

  @override
  void initState() {
    super.initState();
    final savedBaseUrl = resolveInitialLoginBaseUrl(
      savedBaseUrl: ref.read(sessionStoreProvider).baseUrl,
      isWeb: kIsWeb,
    );
    final match = _schemePrefixPattern.firstMatch(savedBaseUrl);
    if (match != null) {
      _protocol = match.group(1)!;
      _baseUrlController.text = savedBaseUrl.substring(match.end);
    } else {
      _baseUrlController.text = savedBaseUrl;
    }
    _loadSavedCredentials();
  }

  Future<void> _loadSavedCredentials() async {
    final store = ref.read(credentialStoreProvider);
    final username = await store.readUsername();
    final password = await store.readPassword();
    if (!mounted) return;
    if (username != null && username.isNotEmpty) {
      _usernameController.text = username;
    }
    if (password != null && password.isNotEmpty) {
      _passwordController.text = password;
    }
  }

  @override
  void dispose() {
    for (final d in [
      _baseUrlController,
      _usernameController,
      _passwordController,
      _baseUrlFocus,
      _usernameFocus,
      _passwordFocus,
    ]) {
      d.dispose();
    }
    super.dispose();
  }

  Future<void> _handleSubmit() async {
    if (widget.isSubmitting) return;
    if (!_hasAttemptedSubmit) setState(() => _hasAttemptedSubmit = true);
    if (!(_formKey.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    await widget.onSubmit(
      baseUrl: '$_protocol://${_baseUrlController.text.trim()}',
      username: _usernameController.text.trim(),
      password: _passwordController.text,
    );
  }

  String? _validateBaseUrl(AppLocalizations l10n, String? value) {
    final host = value?.trim() ?? '';
    if (host.isEmpty) return l10n.loginServerRequired;
    if (host.contains(RegExp(r'\s'))) return l10n.loginServerInvalid;
    final uri = Uri.tryParse('$_protocol://$host');
    return uri == null || uri.host.isEmpty ? l10n.loginServerInvalid : null;
  }

  /// 用户粘贴/输入含协议前缀的完整 URL 时，自动剥离前缀并切换下拉。
  void _handleBaseUrlChanged(String value) {
    final match = _schemePrefixPattern.firstMatch(value);
    if (match == null) return;
    final rest = value.substring(match.end);
    setState(() => _protocol = match.group(1)!);
    _baseUrlController.value = TextEditingValue(
      text: rest,
      selection: TextSelection.collapsed(offset: rest.length),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final fields = _buildFields(context, l10n);
    final radius = context.appRadius.xlBorder;
    final dark = Theme.of(context).brightness == Brightness.dark;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.appColors.surfaceElevated.withValues(
          alpha: dark ? 0.08 : 0.44,
        ),
        borderRadius: radius,
        boxShadow: context.appShadows.panel,
      ),
      child: AppSurface(
        borderRadius: radius,
        padding: EdgeInsets.all(widget.compact ? spacing.lg : spacing.xl),
        child: Form(
          key: _formKey,
          autovalidateMode: _hasAttemptedSubmit
              ? AutovalidateMode.onUserInteraction
              : AutovalidateMode.disabled,
          child: widget.compact
              ? _buildCompactBody(context, l10n, fields)
              : _buildWideBody(context, l10n, fields),
        ),
      ),
    );
  }

  Widget _buildCompactBody(
    BuildContext context,
    AppLocalizations l10n,
    ({Widget server, Widget username, Widget password}) fields,
  ) {
    final spacing = context.appSpacing;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.loginWelcomeTitle,
          style: context.appText.display.copyWith(height: 1.12),
        ),
        SizedBox(height: spacing.lg),
        fields.server,
        SizedBox(height: spacing.md),
        fields.username,
        SizedBox(height: spacing.md),
        fields.password,
        if (widget.submitError != null) ...[
          SizedBox(height: spacing.md),
          _buildErrorBlock(context, l10n),
        ],
        SizedBox(height: spacing.lg),
        _buildSubmitButton(context, l10n),
        SizedBox(height: spacing.md),
        _buildTrustLine(context, l10n, centered: true),
      ],
    );
  }

  Widget _buildWideBody(
    BuildContext context,
    AppLocalizations l10n,
    ({Widget server, Widget username, Widget password}) fields,
  ) {
    final spacing = context.appSpacing;
    final buttonWidth = spacing.xxxl * 4 + spacing.lg;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Row(
                children: [
                  Flexible(
                    child: Text(
                      l10n.loginDockTitle,
                      overflow: TextOverflow.ellipsis,
                      style: context.appText.headline,
                    ),
                  ),
                  SizedBox(width: spacing.sm),
                  Flexible(
                    child: Text(
                      l10n.loginDockSubtitle,
                      overflow: TextOverflow.ellipsis,
                      style: context.appText.micro,
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(width: spacing.md),
            _buildTrustLine(context, l10n),
          ],
        ),
        if (widget.submitError != null) ...[
          SizedBox(height: spacing.md),
          _buildErrorBlock(context, l10n),
        ],
        SizedBox(height: spacing.lg),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 4, child: fields.server),
            SizedBox(width: spacing.md),
            Expanded(flex: 2, child: fields.username),
            SizedBox(width: spacing.md),
            Expanded(flex: 2, child: fields.password),
            SizedBox(width: spacing.lg),
            Padding(
              padding: EdgeInsets.only(top: spacing.lg + spacing.sm),
              child: SizedBox(
                width: buttonWidth,
                child: _buildSubmitButton(context, l10n),
              ),
            ),
          ],
        ),
      ],
    );
  }

  ({Widget server, Widget username, Widget password}) _buildFields(
    BuildContext context,
    AppLocalizations l10n,
  ) {
    final iconSize = context.appComponentTokens.iconSizeSm;
    final radius = context.appRadius.mdBorder;
    final muted = context.appTextPalette.muted;
    final iconPadding = EdgeInsets.all(context.appSpacing.xs);
    final enabled = !widget.isSubmitting;

    AppTextField buildField({
      required TextEditingController controller,
      required FocusNode focusNode,
      required String label,
      required String hintText,
      required TextInputAction action,
      required FormFieldValidator<String> validator,
      required ValueChanged<String> onSubmitted,
      required Widget prefix,
      Widget? suffix,
      String? helperText,
      TextInputType? keyboardType,
      ValueChanged<String>? onChanged,
      bool obscureText = false,
    }) {
      return AppTextField(
        controller: controller,
        focusNode: focusNode,
        label: label,
        hintText: hintText,
        helperText: helperText,
        keyboardType: keyboardType,
        textInputAction: action,
        obscureText: obscureText,
        enabled: enabled,
        validator: validator,
        onChanged: onChanged,
        onFieldSubmitted: onSubmitted,
        prefix: prefix,
        suffix: suffix,
        borderRadius: radius,
        height: widget.fieldHeight,
      );
    }

    return (
      server: buildField(
        controller: _baseUrlController,
        focusNode: _baseUrlFocus,
        label: l10n.loginServerAddress,
        hintText: '127.0.0.1:38000',
        helperText: widget.compact
            ? l10n.loginServerHelper
            : l10n.loginServerHelperShort,
        keyboardType: TextInputType.url,
        action: TextInputAction.next,
        validator: (value) => _validateBaseUrl(l10n, value),
        onChanged: _handleBaseUrlChanged,
        onSubmitted: (_) => _usernameFocus.requestFocus(),
        prefix: LoginProtocolPrefix(
          protocol: _protocol,
          enabled: enabled,
          onChanged: (protocol) {
            if (protocol != _protocol) setState(() => _protocol = protocol);
          },
        ),
        suffix: AppIconButton(
          tooltip: l10n.loginServerHelpTooltip,
          padding: iconPadding,
          onPressed: enabled ? widget.onOpenDeployGuide : null,
          icon: Icon(Icons.help_outline_rounded, size: iconSize),
        ),
      ),
      username: buildField(
        controller: _usernameController,
        focusNode: _usernameFocus,
        label: l10n.loginUsername,
        hintText: l10n.loginUsername,
        helperText: l10n.loginDefaultCredentialHelper,
        action: TextInputAction.next,
        validator: (value) => (value ?? '').trim().isEmpty
            ? l10n.loginFieldRequired(l10n.loginUsername)
            : null,
        onSubmitted: (_) => _passwordFocus.requestFocus(),
        prefix: Icon(
          Icons.person_outline_rounded,
          size: iconSize,
          color: muted,
        ),
      ),
      password: buildField(
        controller: _passwordController,
        focusNode: _passwordFocus,
        label: l10n.loginPassword,
        hintText: l10n.loginPassword,
        helperText: l10n.loginDefaultCredentialHelper,
        obscureText: _isPasswordObscured,
        action: TextInputAction.done,
        validator: (value) => (value ?? '').trim().isEmpty
            ? l10n.loginFieldRequired(l10n.loginPassword)
            : null,
        onSubmitted: (_) => _handleSubmit(),
        prefix: Icon(Icons.lock_outline_rounded, size: iconSize, color: muted),
        suffix: AppIconButton(
          key: const Key('login-password-toggle'),
          tooltip: _isPasswordObscured
              ? l10n.loginShowPassword
              : l10n.loginHidePassword,
          padding: iconPadding,
          onPressed: enabled
              ? () => setState(() => _isPasswordObscured = !_isPasswordObscured)
              : null,
          icon: Icon(
            _isPasswordObscured
                ? Icons.visibility_off_outlined
                : Icons.visibility_outlined,
            size: iconSize,
          ),
        ),
      ),
    );
  }

  Widget _buildErrorBlock(BuildContext context, AppLocalizations l10n) {
    final spacing = context.appSpacing;
    final showAppleLocalNetworkHint =
        !kIsWeb &&
        widget.showDeployHelp &&
        (defaultTargetPlatform == TargetPlatform.macOS ||
            defaultTargetPlatform == TargetPlatform.iOS);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: spacing.sm,
      children: [
        AppInlineErrorBanner(
          key: const Key('login-error-message'),
          message: widget.submitError!,
          tone: AppInlineErrorTone.error,
        ),
        if (showAppleLocalNetworkHint)
          Row(
            key: const Key('login-local-network-permission-hint'),
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.wifi_tethering_rounded,
                size: context.appComponentTokens.iconSizeXs,
                color: context.appTextPalette.muted,
              ),
              SizedBox(width: spacing.xs),
              Expanded(
                child: Text(
                  defaultTargetPlatform == TargetPlatform.iOS
                      ? l10n.loginLocalNetworkPermissionHintIos
                      : l10n.loginLocalNetworkPermissionHintMacos,
                  style: context.appText.caption,
                ),
              ),
            ],
          ),
        if (widget.showDeployHelp)
          AppTextButton(
            label: l10n.loginDeployGuideInError,
            icon: Icon(
              Icons.open_in_new_rounded,
              size: context.appComponentTokens.iconSizeSm,
            ),
            size: AppTextButtonSize.small,
            onPressed: widget.isSubmitting ? null : widget.onOpenDeployGuide,
          ),
      ],
    );
  }

  Widget _buildSubmitButton(BuildContext context, AppLocalizations l10n) {
    final radius = context.appRadius.pillBorder;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: widget.isSubmitting
            ? const []
            : [
                BoxShadow(
                  color: Theme.of(context).colorScheme.primary.withValues(
                    alpha: context.appOverlayTokens.surfaceShadowAlpha,
                  ),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
      ),
      child: SizedBox(
        width: double.infinity,
        child: AppButton(
          key: const Key('login-submit-button'),
          label: widget.isSubmitting
              ? l10n.loginSubmitting
              : l10n.loginEnterLibrary,
          variant: AppButtonVariant.primary,
          size: AppButtonSize.large,
          borderRadius: radius,
          isLoading: widget.isSubmitting,
          trailingIcon: widget.isSubmitting
              ? null
              : const Icon(Icons.arrow_forward_rounded),
          onPressed: widget.isSubmitting ? null : _handleSubmit,
        ),
      ),
    );
  }

  Widget _buildTrustLine(
    BuildContext context,
    AppLocalizations l10n, {
    bool centered = false,
  }) {
    return Row(
      mainAxisAlignment: centered
          ? MainAxisAlignment.center
          : MainAxisAlignment.end,
      mainAxisSize: centered ? MainAxisSize.max : MainAxisSize.min,
      children: [
        Icon(
          Icons.shield_outlined,
          size: context.appComponentTokens.iconSize3xs,
          color: context.appTextPalette.muted,
        ),
        SizedBox(width: context.appSpacing.xs),
        Flexible(
          child: Text(
            l10n.loginTrustLine,
            overflow: TextOverflow.ellipsis,
            style: context.appText.micro,
          ),
        ),
      ],
    );
  }
}
