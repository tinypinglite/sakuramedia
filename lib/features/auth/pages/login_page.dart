import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/language/app_language.dart';
import 'package:sakuramedia/app/language/providers/language_providers.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/app/providers/external_url_provider.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/core/network/api_exception.dart';
import 'package:sakuramedia/core/platform/app_platform.dart';
import 'package:sakuramedia/core/session/providers/credential_store_provider.dart';
import 'package:sakuramedia/core/session/providers/session_store_provider.dart';
import 'package:sakuramedia/features/auth/widgets/login_visuals.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_icon_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_text_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_inline_error_banner.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/forms/app_text_field.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_notice_card.dart';
import 'package:sakuramedia/widgets/base/layout/surface/app_surface.dart';
import 'package:sakuramedia/widgets/base/overlays/app_adaptive_modal.dart';
import 'package:sakuramedia/widgets/shell/window/app_windows_caption.dart';

const double _wideViewportMinHeight = 700;
const double _scrollFallbackMinHeight = 560;
const double _largeTextThreshold = 1.25;
const String _deployGuideUrl =
    'https://tinypinglite.github.io/sakuramedia/guide/quick-start';
final RegExp _schemePrefixPattern = RegExp(r'^(https?)://');

class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key, required this.platform});

  final AppPlatform platform;

  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final GlobalKey _compactFormContentKey = GlobalKey(
    debugLabel: 'login-compact-form-content',
  );
  final TextEditingController _baseUrlController = TextEditingController();
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final FocusNode _baseUrlFocusNode = FocusNode();
  final FocusNode _usernameFocusNode = FocusNode();
  final FocusNode _passwordFocusNode = FocusNode();

  bool _isSubmitting = false;
  bool _isPasswordObscured = true;
  bool _hasAttemptedSubmit = false;
  bool _languageTouched = false;
  String? _submitError;
  bool _showFirstRunNotice = false;
  bool _showDeployHelp = false;
  String _protocol = 'http';

  @override
  void initState() {
    super.initState();
    final savedBaseUrl = ref.read(sessionStoreProvider).baseUrl.trim();
    final match = _schemePrefixPattern.firstMatch(savedBaseUrl);
    if (match != null) {
      _protocol = match.group(1)!;
      _baseUrlController.text = savedBaseUrl.substring(match.end);
    } else {
      _baseUrlController.text = savedBaseUrl;
    }
    _showFirstRunNotice = savedBaseUrl.isEmpty;
    unawaited(_loadSavedCredentials());
  }

  Future<void> _loadSavedCredentials() async {
    final credentialStore = ref.read(credentialStoreProvider);
    final username = await credentialStore.readUsername();
    final password = await credentialStore.readPassword();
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
    _baseUrlController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    _baseUrlFocusNode.dispose();
    _usernameFocusNode.dispose();
    _passwordFocusNode.dispose();
    super.dispose();
  }

  Future<void> _submitLogin() async {
    if (_isSubmitting) return;
    if (!_hasAttemptedSubmit) {
      setState(() => _hasAttemptedSubmit = true);
    }
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final l10n = AppLocalizations.of(context);
    FocusScope.of(context).unfocus();
    setState(() {
      _isSubmitting = true;
      _submitError = null;
      _showDeployHelp = false;
    });

    final sessionStore = ref.read(sessionStoreProvider);
    final authApi = ref.read(authApiProvider);
    final accountApi = ref.read(accountApiProvider);
    final selectedLanguage = ref.read(appLanguageControllerProvider);

    try {
      await sessionStore.saveBaseUrl(
        '$_protocol://${_baseUrlController.text.trim()}',
      );
      final tokens = await authApi.login(
        username: _usernameController.text.trim(),
        password: _passwordController.text,
      );

      if (_languageTouched) {
        // 登录页的显式选择优先；保存失败不阻塞进入应用，设置页可重试。
        try {
          await accountApi.updateLanguage(selectedLanguage.apiTag);
        } catch (_) {}
      } else {
        await ref
            .read(appLanguageControllerProvider.notifier)
            .applyServerLanguage(tokens.user.language);
      }

      if (!mounted) return;
      context.go(overviewPathForPlatform(widget.platform));
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _submitError = apiErrorMessage(
          error,
          fallback: l10n.loginErrorFallback,
          l10n: l10n,
        );
        _showDeployHelp = error.isTransportFailure;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _submitError = l10n.loginErrorNetwork;
        _showDeployHelp = true;
      });
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  Future<void> _openDeployGuide() async {
    final l10n = AppLocalizations.of(context);
    final opened = await ref.read(externalUrlOpenerProvider)(
      Uri.parse(_deployGuideUrl),
    );
    if (!opened && mounted) {
      showToast(
        l10n.loginOpenBrowserFailed,
        context: context,
        tone: AppToastTone.error,
      );
    }
  }

  void _dismissFirstRunNotice() {
    setState(() => _showFirstRunNotice = false);
  }

  Future<void> _showFirstRunDetails() async {
    if (_isSubmitting) return;
    final l10n = AppLocalizations.of(context);
    await showAppAdaptiveModal<void>(
      context: context,
      modalKey: const Key('login-first-run-modal'),
      desktopWidth: 440,
      mobileMaxHeightFactor: 0.8,
      variant: widget.platform == AppPlatform.mobile
          ? AppAdaptiveModalVariant.drawer
          : AppAdaptiveModalVariant.dialog,
      builder: (modalContext) {
        final spacing = modalContext.appSpacing;
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            AppNoticeCard(
              leadingIcon: Icons.dns_outlined,
              title: l10n.loginFirstRunTitle,
              description: l10n.loginFirstRunDescription,
            ),
            SizedBox(height: spacing.lg),
            SizedBox(
              width: double.infinity,
              child: AppButton(
                key: const Key('login-open-deploy-guide'),
                label: l10n.loginViewDeployGuide,
                variant: AppButtonVariant.primary,
                icon: const Icon(Icons.open_in_new_rounded),
                onPressed: _openDeployGuide,
              ),
            ),
            SizedBox(height: spacing.sm),
            AppTextButton(
              key: const Key('login-dismiss-first-run-modal'),
              label: l10n.loginHaveServer,
              onPressed: () {
                Navigator.of(modalContext).pop();
                if (mounted) _dismissFirstRunNotice();
              },
            ),
          ],
        );
      },
    );
  }

  String? _validateBaseUrl(AppLocalizations l10n, String? value) {
    final host = value?.trim() ?? '';
    if (host.isEmpty) return l10n.loginServerRequired;
    if (host.contains(RegExp(r'\s'))) return l10n.loginServerInvalid;
    final uri = Uri.tryParse('$_protocol://$host');
    if (uri == null || uri.host.isEmpty) return l10n.loginServerInvalid;
    return null;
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

  void _handleProtocolChanged(String protocol) {
    if (protocol != _protocol) setState(() => _protocol = protocol);
  }

  void _handleLanguageSelected(AppLanguage language) {
    setState(() => _languageTouched = true);
    unawaited(
      ref.read(appLanguageControllerProvider.notifier).setLanguage(language),
    );
  }

  String? _validateRequired(
    AppLocalizations l10n,
    String label,
    String? value,
  ) {
    return (value ?? '').trim().isEmpty ? l10n.loginFieldRequired(label) : null;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final currentLanguage = ref.watch(appLanguageControllerProvider);
    final colors = context.appColors;
    final spacing = context.appSpacing;
    final viewInsets = MediaQuery.viewInsetsOf(context);
    final largeText =
        MediaQuery.textScalerOf(context).scale(14) / 14 > _largeTextThreshold;
    final fieldHeight =
        context.appComponentTokens.buttonHeightLg + (largeText ? 8 : 0);

    return Scaffold(
      appBar: usesAppWindowsCaption
          ? PreferredSize(
              preferredSize: Size.fromHeight(
                context.appComponentTokens.desktopTitleBarHeight,
              ),
              child: const AppWindowsCaption(standalone: true),
            )
          : null,
      backgroundColor: colors.surfacePage,
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          const LoginAtmosphere(),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final wideLayout =
                    constraints.maxWidth >=
                        context.appLayoutTokens.breakpointDesktop &&
                    constraints.maxHeight >= _wideViewportMinHeight &&
                    !largeText;
                final scrollFallback =
                    viewInsets.bottom > 0 ||
                    largeText ||
                    constraints.maxHeight < _scrollFallbackMinHeight ||
                    _submitError != null;
                final horizontalPadding = wideLayout
                    ? spacing.xxxl + spacing.xl
                    : spacing.lg;
                final topPadding = wideLayout
                    ? spacing.xxl + spacing.md
                    : spacing.lg;
                final bottomPadding = wideLayout ? spacing.xxl : spacing.lg;
                final availableHeight = math.max(
                  0.0,
                  constraints.maxHeight - topPadding - bottomPadding,
                );

                final content = ConstrainedBox(
                  constraints: BoxConstraints(minHeight: availableHeight),
                  child: Form(
                    key: _formKey,
                    autovalidateMode: _hasAttemptedSubmit
                        ? AutovalidateMode.onUserInteraction
                        : AutovalidateMode.disabled,
                    child: wideLayout
                        ? _buildWideLayout(
                            context,
                            l10n,
                            currentLanguage: currentLanguage,
                            heroWidth: math.min(
                              540.0,
                              constraints.maxWidth * 0.46,
                            ),
                            fieldHeight: fieldHeight,
                          )
                        : _buildCompactLayout(
                            context,
                            l10n,
                            currentLanguage: currentLanguage,
                            centerVertically:
                                !scrollFallback &&
                                constraints.maxHeight > constraints.maxWidth,
                            fieldHeight: fieldHeight,
                          ),
                  ),
                );
                final padding = EdgeInsets.fromLTRB(
                  horizontalPadding,
                  topPadding,
                  horizontalPadding,
                  bottomPadding,
                );

                if (!scrollFallback) {
                  return Padding(padding: padding, child: content);
                }
                return SingleChildScrollView(
                  key: const Key('login-page-scroll'),
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  physics: const ClampingScrollPhysics(),
                  padding: padding,
                  child: content,
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopBar(AppLanguage currentLanguage) {
    return LoginTopBar(
      currentLanguage: currentLanguage,
      enabled: !_isSubmitting,
      onLanguageSelected: _handleLanguageSelected,
    );
  }

  Widget _buildCompactLayout(
    BuildContext context,
    AppLocalizations l10n, {
    required AppLanguage currentLanguage,
    required bool centerVertically,
    required double fieldHeight,
  }) {
    final spacing = context.appSpacing;
    final formContent = ConstrainedBox(
      key: _compactFormContentKey,
      constraints: const BoxConstraints(maxWidth: 480),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (_showFirstRunNotice) ...<Widget>[
            _buildCompactFirstRunEntry(context, l10n),
            SizedBox(height: spacing.md),
          ],
          _buildFormSurface(
            context,
            padding: spacing.lg,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  l10n.loginWelcomeTitle,
                  style: context.appText.display.copyWith(height: 1.12),
                ),
                SizedBox(height: spacing.lg),
                _buildServerField(
                  context,
                  l10n,
                  compact: true,
                  height: fieldHeight,
                ),
                SizedBox(height: spacing.md),
                _buildUsernameField(context, l10n, height: fieldHeight),
                SizedBox(height: spacing.md),
                _buildPasswordField(context, l10n, height: fieldHeight),
                if (_submitError != null) ...<Widget>[
                  SizedBox(height: spacing.md),
                  _buildErrorBlock(context, l10n),
                ],
                SizedBox(height: spacing.lg),
                _buildSubmitButton(context, l10n),
                SizedBox(height: spacing.md),
                _buildTrustLine(context, l10n, centered: true),
              ],
            ),
          ),
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _buildTopBar(currentLanguage),
        if (centerVertically)
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(top: spacing.lg),
              child: Center(child: formContent),
            ),
          )
        else ...<Widget>[
          SizedBox(height: spacing.lg),
          Center(child: formContent),
        ],
      ],
    );
  }

  Widget _buildWideLayout(
    BuildContext context,
    AppLocalizations l10n, {
    required AppLanguage currentLanguage,
    required double heroWidth,
    required double fieldHeight,
  }) {
    final spacing = context.appSpacing;
    final buttonWidth = spacing.xxxl * 4 + spacing.lg;
    return Column(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _buildTopBar(currentLanguage),
            SizedBox(height: spacing.xxl + spacing.md),
            Align(
              alignment: Alignment.centerLeft,
              child: SizedBox(
                width: heroWidth,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    _buildHero(context, l10n),
                    if (_showFirstRunNotice) ...[
                      SizedBox(height: spacing.xl),
                      _buildFirstRunNotice(context, l10n),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
        Padding(
          padding: EdgeInsets.only(top: spacing.xxl),
          child: _buildFormSurface(
            context,
            padding: spacing.xl,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Row(
                        children: <Widget>[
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
                if (_submitError != null) ...<Widget>[
                  SizedBox(height: spacing.md),
                  _buildErrorBlock(context, l10n),
                ],
                SizedBox(height: spacing.lg),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(
                      flex: 4,
                      child: _buildServerField(
                        context,
                        l10n,
                        compact: false,
                        height: fieldHeight,
                      ),
                    ),
                    SizedBox(width: spacing.md),
                    Expanded(
                      flex: 2,
                      child: _buildUsernameField(
                        context,
                        l10n,
                        height: fieldHeight,
                      ),
                    ),
                    SizedBox(width: spacing.md),
                    Expanded(
                      flex: 2,
                      child: _buildPasswordField(
                        context,
                        l10n,
                        height: fieldHeight,
                      ),
                    ),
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
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFormSurface(
    BuildContext context, {
    required double padding,
    required Widget child,
  }) {
    final radius = context.appRadius;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.appColors.surfaceElevated.withValues(
          alpha: dark ? 0.08 : 0.44,
        ),
        borderRadius: radius.xlBorder,
        boxShadow: context.appShadows.panel,
      ),
      child: AppSurface(
        key: const Key('login-main-card'),
        borderRadius: radius.xlBorder,
        padding: EdgeInsets.all(padding),
        child: child,
      ),
    );
  }

  Widget _buildHero(BuildContext context, AppLocalizations l10n) {
    final spacing = context.appSpacing;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          l10n.loginHeroEyebrow,
          style: context.appText.micro.copyWith(
            fontWeight: FontWeight.w500,
            letterSpacing: 2.2,
          ),
        ),
        SizedBox(height: spacing.lg),
        Text(
          l10n.loginHeroTitle,
          style: context.appText.displayHuge.copyWith(
            height: 1.16,
            letterSpacing: -1,
          ),
        ),
        SizedBox(height: spacing.lg),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 430),
          child: Text(
            l10n.loginHeroDescription,
            style: context.appText.bodySoft.copyWith(height: 1.7),
          ),
        ),
      ],
    );
  }

  Widget _buildFirstRunNotice(BuildContext context, AppLocalizations l10n) {
    final spacing = context.appSpacing;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        AppNoticeCard(
          key: const Key('login-first-run-notice'),
          leadingIcon: Icons.dns_outlined,
          title: l10n.loginFirstRunTitle,
          description: l10n.loginFirstRunDescription,
        ),
        SizedBox(height: spacing.sm),
        Wrap(
          spacing: spacing.sm,
          runSpacing: spacing.xs,
          children: <Widget>[
            AppTextButton(
              key: const Key('login-open-deploy-guide'),
              label: l10n.loginViewDeployGuide,
              icon: Icon(
                Icons.open_in_new_rounded,
                size: context.appComponentTokens.iconSizeSm,
              ),
              size: AppTextButtonSize.small,
              onPressed: _isSubmitting ? null : _openDeployGuide,
            ),
            AppTextButton(
              key: const Key('login-dismiss-first-run'),
              label: l10n.loginHaveServer,
              size: AppTextButtonSize.small,
              onPressed: _isSubmitting ? null : _dismissFirstRunNotice,
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildCompactFirstRunEntry(
    BuildContext context,
    AppLocalizations l10n,
  ) {
    final spacing = context.appSpacing;
    final iconSize = context.appComponentTokens.iconSizeSm;
    return Row(
      key: const Key('login-first-run-notice'),
      children: <Widget>[
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: AppTextButton(
              key: const Key('login-first-run-details'),
              label: l10n.loginFirstRunTitle,
              icon: Icon(Icons.dns_outlined, size: iconSize),
              trailingIcon: Icon(Icons.chevron_right_rounded, size: iconSize),
              size: AppTextButtonSize.small,
              emphasis: AppTextButtonEmphasis.accent,
              onPressed: _isSubmitting ? null : _showFirstRunDetails,
            ),
          ),
        ),
        SizedBox(width: spacing.xs),
        AppIconButton(
          key: const Key('login-dismiss-first-run'),
          tooltip: l10n.commonClose,
          icon: Icon(Icons.close_rounded, size: iconSize),
          onPressed: _isSubmitting ? null : _dismissFirstRunNotice,
        ),
      ],
    );
  }

  Widget _buildServerField(
    BuildContext context,
    AppLocalizations l10n, {
    required bool compact,
    required double height,
  }) {
    return AppTextField(
      fieldKey: const Key('login-form-base-url'),
      controller: _baseUrlController,
      focusNode: _baseUrlFocusNode,
      label: l10n.loginServerAddress,
      helperText: compact
          ? l10n.loginServerHelper
          : l10n.loginServerHelperShort,
      keyboardType: TextInputType.url,
      textInputAction: TextInputAction.next,
      enabled: !_isSubmitting,
      validator: (value) => _validateBaseUrl(l10n, value),
      onChanged: _handleBaseUrlChanged,
      onFieldSubmitted: (_) => _usernameFocusNode.requestFocus(),
      hintText: '127.0.0.1:38000',
      prefix: LoginProtocolPrefix(
        protocol: _protocol,
        enabled: !_isSubmitting,
        onChanged: _handleProtocolChanged,
      ),
      suffix: AppIconButton(
        key: const Key('login-base-url-help'),
        tooltip: l10n.loginServerHelpTooltip,
        padding: EdgeInsets.all(context.appSpacing.xs),
        onPressed: _isSubmitting ? null : _openDeployGuide,
        icon: Icon(
          Icons.help_outline_rounded,
          size: context.appComponentTokens.iconSizeSm,
        ),
      ),
      borderRadius: context.appRadius.mdBorder,
      height: height,
    );
  }

  Widget _buildUsernameField(
    BuildContext context,
    AppLocalizations l10n, {
    required double height,
  }) {
    return AppTextField(
      fieldKey: const Key('login-form-username'),
      controller: _usernameController,
      focusNode: _usernameFocusNode,
      label: l10n.loginUsername,
      textInputAction: TextInputAction.next,
      enabled: !_isSubmitting,
      validator: (value) => _validateRequired(l10n, l10n.loginUsername, value),
      onFieldSubmitted: (_) => _passwordFocusNode.requestFocus(),
      hintText: l10n.loginUsername,
      prefix: Icon(
        Icons.person_outline_rounded,
        size: context.appComponentTokens.iconSizeSm,
        color: context.appTextPalette.muted,
      ),
      borderRadius: context.appRadius.mdBorder,
      height: height,
    );
  }

  Widget _buildPasswordField(
    BuildContext context,
    AppLocalizations l10n, {
    required double height,
  }) {
    return AppTextField(
      fieldKey: const Key('login-form-password'),
      controller: _passwordController,
      focusNode: _passwordFocusNode,
      label: l10n.loginPassword,
      obscureText: _isPasswordObscured,
      textInputAction: TextInputAction.done,
      enabled: !_isSubmitting,
      validator: (value) => _validateRequired(l10n, l10n.loginPassword, value),
      onFieldSubmitted: (_) => _submitLogin(),
      hintText: l10n.loginPassword,
      prefix: Icon(
        Icons.lock_outline_rounded,
        size: context.appComponentTokens.iconSizeSm,
        color: context.appTextPalette.muted,
      ),
      suffix: AppIconButton(
        key: const Key('login-password-toggle'),
        tooltip: _isPasswordObscured
            ? l10n.loginShowPassword
            : l10n.loginHidePassword,
        padding: EdgeInsets.all(context.appSpacing.xs),
        onPressed: _isSubmitting
            ? null
            : () => setState(() => _isPasswordObscured = !_isPasswordObscured),
        icon: Icon(
          _isPasswordObscured
              ? Icons.visibility_off_outlined
              : Icons.visibility_outlined,
          size: context.appComponentTokens.iconSizeSm,
        ),
      ),
      borderRadius: context.appRadius.mdBorder,
      height: height,
    );
  }

  Widget _buildErrorBlock(BuildContext context, AppLocalizations l10n) {
    final spacing = context.appSpacing;
    final showAppleLocalNetworkHint =
        _showDeployHelp &&
        (defaultTargetPlatform == TargetPlatform.macOS ||
            defaultTargetPlatform == TargetPlatform.iOS);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        AppInlineErrorBanner(
          key: const Key('login-error-message'),
          message: _submitError!,
          tone: AppInlineErrorTone.error,
        ),
        if (showAppleLocalNetworkHint) ...[
          SizedBox(height: spacing.sm),
          Row(
            key: const Key('login-local-network-permission-hint'),
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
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
        ],
        if (_showDeployHelp) ...<Widget>[
          SizedBox(height: spacing.sm),
          AppTextButton(
            key: const Key('login-error-deploy-guide'),
            label: l10n.loginDeployGuideInError,
            icon: Icon(
              Icons.open_in_new_rounded,
              size: context.appComponentTokens.iconSizeSm,
            ),
            size: AppTextButtonSize.small,
            onPressed: _isSubmitting ? null : _openDeployGuide,
          ),
        ],
      ],
    );
  }

  Widget _buildSubmitButton(BuildContext context, AppLocalizations l10n) {
    final radius = context.appRadius;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius.pillBorder,
        boxShadow: _isSubmitting
            ? const <BoxShadow>[]
            : <BoxShadow>[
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
          label: _isSubmitting ? l10n.loginSubmitting : l10n.loginEnterLibrary,
          variant: AppButtonVariant.primary,
          size: AppButtonSize.large,
          borderRadius: radius.pillBorder,
          isLoading: _isSubmitting,
          trailingIcon: _isSubmitting
              ? null
              : const Icon(Icons.arrow_forward_rounded),
          onPressed: _isSubmitting ? null : _submitLogin,
        ),
      ),
    );
  }

  Widget _buildTrustLine(
    BuildContext context,
    AppLocalizations l10n, {
    bool centered = false,
  }) {
    final spacing = context.appSpacing;
    return Row(
      mainAxisAlignment: centered
          ? MainAxisAlignment.center
          : MainAxisAlignment.end,
      mainAxisSize: centered ? MainAxisSize.max : MainAxisSize.min,
      children: <Widget>[
        Icon(
          Icons.shield_outlined,
          size: context.appComponentTokens.iconSize3xs,
          color: context.appTextPalette.muted,
        ),
        SizedBox(width: spacing.xs),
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
