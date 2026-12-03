import 'dart:math' as math;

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
import 'package:sakuramedia/core/session/providers/session_store_provider.dart';
import 'package:sakuramedia/features/auth/widgets/login_form_card.dart';
import 'package:sakuramedia/features/auth/widgets/login_visuals.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/shell/window/app_windows_caption.dart';

const double _wideViewportMinHeight = 700;
const double _scrollFallbackMinHeight = 560;
const double _largeTextThreshold = 1.25;
const String _deployGuideUrl =
    'https://tinypinglite.github.io/sakuramedia/guide/quick-start';

class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key, required this.platform});

  final AppPlatform platform;

  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  /// 键盘弹出或窗口跨断点切换布局形态时保留输入焦点与软键盘连接。
  final _formCardKey = GlobalKey(debugLabel: 'login-form-card');

  bool _isSubmitting = false;
  bool _languageTouched = false;
  String? _submitError;
  bool _showFirstRunNotice = false;
  bool _showDeployHelp = false;

  @override
  void initState() {
    super.initState();
    _showFirstRunNotice = ref.read(sessionStoreProvider).baseUrl.trim().isEmpty;
  }

  Future<void> _submitLogin({
    required String baseUrl,
    required String username,
    required String password,
  }) async {
    if (_isSubmitting) return;
    final l10n = AppLocalizations.of(context);
    setState(() {
      _isSubmitting = true;
      _submitError = null;
      _showDeployHelp = false;
    });

    final selectedLanguage = ref.read(appLanguageControllerProvider);
    final accountApi = ref.read(accountApiProvider);
    final languageController = ref.read(appLanguageControllerProvider.notifier);
    try {
      await ref.read(sessionStoreProvider).saveBaseUrl(baseUrl);
      final tokens = await ref
          .read(authApiProvider)
          .createToken(username: username, password: password);

      // saveTokens 会同步触发 GoRouter 重定向并可能卸载 LoginPage，必须使用提前捕获的依赖完成语言同步。
      if (_languageTouched) {
        // 登录页的显式选择优先；保存失败不阻塞进入应用，设置页可重试。
        try {
          await accountApi.updateLanguage(selectedLanguage.apiTag);
        } catch (_) {}
      } else {
        await languageController.applyServerLanguage(tokens.user.language);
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
      if (mounted) setState(() => _isSubmitting = false);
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

  void _handleLanguageSelected(AppLanguage language) {
    setState(() => _languageTouched = true);
    ref.read(appLanguageControllerProvider.notifier).setLanguage(language);
  }

  @override
  Widget build(BuildContext context) {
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
      backgroundColor: context.appColors.surfacePage,
      body: Stack(
        fit: StackFit.expand,
        children: [
          const LoginAtmosphere(),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final wide =
                    constraints.maxWidth >=
                        context.appLayoutTokens.breakpointDesktop &&
                    constraints.maxHeight >= _wideViewportMinHeight &&
                    !largeText;
                final scrollFallback =
                    viewInsets.bottom > 0 ||
                    largeText ||
                    constraints.maxHeight < _scrollFallbackMinHeight ||
                    _submitError != null;
                final padding = EdgeInsets.fromLTRB(
                  wide ? spacing.xxxl + spacing.xl : spacing.lg,
                  wide ? spacing.xxl + spacing.md : spacing.lg,
                  wide ? spacing.xxxl + spacing.xl : spacing.lg,
                  wide ? spacing.xxl : spacing.lg,
                );
                final minHeight = math.max(
                  0.0,
                  constraints.maxHeight - padding.vertical,
                );
                final topBar = LoginTopBar(
                  enabled: !_isSubmitting,
                  onLanguageSelected: _handleLanguageSelected,
                );
                final formCard = LoginFormCard(
                  key: _formCardKey,
                  compact: !wide,
                  fieldHeight: fieldHeight,
                  isSubmitting: _isSubmitting,
                  submitError: _submitError,
                  showDeployHelp: _showDeployHelp,
                  onSubmit: _submitLogin,
                  onOpenDeployGuide: _openDeployGuide,
                );

                final content = ConstrainedBox(
                  constraints: BoxConstraints(minHeight: minHeight),
                  child: wide
                      ? _buildWideLayout(
                          context,
                          topBar: topBar,
                          heroWidth: math.min(
                            540.0,
                            constraints.maxWidth * 0.46,
                          ),
                          formCard: formCard,
                        )
                      : _buildCompactLayout(
                          context,
                          topBar: topBar,
                          centerVertically:
                              !scrollFallback &&
                              constraints.maxHeight > constraints.maxWidth,
                          formCard: formCard,
                        ),
                );

                return scrollFallback
                    ? SingleChildScrollView(
                        keyboardDismissBehavior:
                            ScrollViewKeyboardDismissBehavior.onDrag,
                        physics: const ClampingScrollPhysics(),
                        padding: padding,
                        child: content,
                      )
                    : Padding(padding: padding, child: content);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCompactLayout(
    BuildContext context, {
    required Widget topBar,
    required bool centerVertically,
    required Widget formCard,
  }) {
    final spacing = context.appSpacing;
    final compactContainer = ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 480),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_showFirstRunNotice) ...[
            LoginCompactFirstRunEntry(
              platform: widget.platform,
              enabled: !_isSubmitting,
              onOpenDeployGuide: _openDeployGuide,
              onDismiss: () {
                if (mounted) setState(() => _showFirstRunNotice = false);
              },
            ),
            SizedBox(height: spacing.md),
          ],
          formCard,
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        topBar,
        if (centerVertically)
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(top: spacing.lg),
              child: Center(child: compactContainer),
            ),
          )
        else ...[
          SizedBox(height: spacing.lg),
          Center(child: compactContainer),
        ],
      ],
    );
  }

  Widget _buildWideLayout(
    BuildContext context, {
    required Widget topBar,
    required double heroWidth,
    required Widget formCard,
  }) {
    final spacing = context.appSpacing;
    return Column(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            topBar,
            SizedBox(height: spacing.xxl + spacing.md),
            LoginHeroSection(
              width: heroWidth,
              showFirstRunNotice: _showFirstRunNotice,
              enabled: !_isSubmitting,
              onOpenDeployGuide: _openDeployGuide,
              onDismissFirstRun: () =>
                  setState(() => _showFirstRunNotice = false),
            ),
          ],
        ),
        Padding(
          padding: EdgeInsets.only(top: spacing.xxl),
          child: formCard,
        ),
      ],
    );
  }
}
