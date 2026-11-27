import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/app/providers/external_url_provider.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/features/configuration/data/api/provider_login_api.dart';
import 'package:sakuramedia/features/configuration/data/dto/provider_catalog_dto.dart';
import 'package:sakuramedia/features/configuration/data/dto/provider_login_dto.dart';
import 'package:sakuramedia/features/configuration/presentation/forms/provider_login_capture.dart';
import 'package:sakuramedia/features/configuration/presentation/forms/provider_login_session_reset.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_inline_spinner.dart';

const _localStorageSnapshotScript = '''
(() => {
  const result = {};
  for (let index = 0; index < localStorage.length; index += 1) {
    const key = localStorage.key(index);
    if (key !== null) result[key] = localStorage.getItem(key);
  }
  return JSON.stringify(result);
})()
''';

const _desktopLoginUserAgent =
    'Mozilla/5.0 (Windows NT 10.0; Win64; x64) '
    'AppleWebKit/537.36 (KHTML, like Gecko) '
    'Chrome/125.0.0.0 Safari/537.36';

const _desktopLoginFocusScript = '''
(() => {
  const viewportWidth = window.innerWidth;
  const pageWidth = Math.max(
    document.documentElement ? document.documentElement.scrollWidth : 0,
    document.body ? document.body.scrollWidth : 0,
  );
  if (pageWidth <= viewportWidth + 80) return true;
  const isVisible = (element) => {
    const rect = element.getBoundingClientRect();
    return rect.width > 0 && rect.height > 0;
  };
  const inputs = Array.from(document.querySelectorAll(
    'input[type="tel"], input[type="password"], input[type="email"], input[type="text"]',
  )).filter(isVisible);
  inputs.sort((a, b) => b.getBoundingClientRect().x - a.getBoundingClientRect().x);
  let target = inputs[0] || null;
  if (!target) {
    const candidates = Array.from(
      document.querySelectorAll('[id*="login" i], [class*="login" i]'),
    )
      .filter(isVisible)
      .filter((element) => {
        const rect = element.getBoundingClientRect();
        return rect.width >= 240 && rect.width <= 520 && rect.height >= 240;
      });
    candidates.sort(
      (a, b) => b.getBoundingClientRect().right - a.getBoundingClientRect().right,
    );
    target = candidates[0] || null;
  }
  if (!target) return false;
  target.scrollIntoView({block: 'center', inline: 'center'});
  return true;
})()
''';

typedef ProviderLoginLauncher =
    Future<ProviderLoginSessionDto?> Function(
      BuildContext context,
      MediaProviderDto provider,
    );

final providerLoginLauncherProvider = Provider<ProviderLoginLauncher>((ref) {
  return (context, provider) =>
      showProviderLoginPage(context: context, provider: provider);
});

Future<ProviderLoginSessionDto?> showProviderLoginPage({
  required BuildContext context,
  required MediaProviderDto provider,
}) {
  final login = provider.libraryLogin;
  if (login == null ||
      login.mode != 'webview' ||
      defaultTargetPlatform == TargetPlatform.linux) {
    return Future<ProviderLoginSessionDto?>.value();
  }
  return Navigator.of(
    context,
    rootNavigator: true,
  ).push<ProviderLoginSessionDto>(
    MaterialPageRoute<ProviderLoginSessionDto>(
      builder: (_) => ProviderLoginPage(
        providerKey: provider.providerKey,
        displayName: provider.displayName,
        login: login,
      ),
    ),
  );
}

enum _LoginStage { preparing, interactive, validating }

class ProviderLoginPage extends ConsumerStatefulWidget {
  const ProviderLoginPage({
    super.key,
    required this.providerKey,
    required this.displayName,
    required this.login,
  });

  final String providerKey;
  final String displayName;
  final ProviderLoginDto login;

  @override
  ConsumerState<ProviderLoginPage> createState() => _ProviderLoginPageState();
}

class _ProviderLoginPageState extends ConsumerState<ProviderLoginPage> {
  InAppWebViewController? _controller;
  Timer? _pollTimer;
  DateTime? _startedAt;
  String? _lastCaptureSignature;
  String? _error;
  _LoginStage _stage = _LoginStage.preparing;
  bool _isPageLoading = true;
  bool _isChecking = false;
  bool _isFocusingLoginPanel = false;
  bool _isClosing = false;
  bool _allowPop = false;
  double _progress = 0;
  int _webViewGeneration = 0;

  bool get _canRetry => !_isClosing && _stage == _LoginStage.interactive;

  @override
  void initState() {
    super.initState();
    unawaited(_prepareWebView());
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  bool _allowed(Uri uri) {
    return (uri.scheme == 'about' && uri.toString() == 'about:blank') ||
        isAllowedProviderLoginUri(uri, widget.login.allowedHosts);
  }

  Future<void> _openExternal(Uri uri) async {
    if (uri.scheme != 'http' && uri.scheme != 'https') return;
    await ref.read(externalUrlOpenerProvider)(uri);
  }

  Future<NavigationActionPolicy> _shouldOverrideUrlLoading(
    InAppWebViewController controller,
    NavigationAction action,
  ) async {
    final uri = action.request.url;
    if (uri == null) return NavigationActionPolicy.CANCEL;
    if (_allowed(uri)) return NavigationActionPolicy.ALLOW;
    if (!isAllowedProviderLoginHttpUri(uri, widget.login.allowedHosts)) {
      await _openExternal(uri);
    }
    return NavigationActionPolicy.CANCEL;
  }

  Future<bool> _onCreateWindow(
    InAppWebViewController controller,
    CreateWindowAction action,
  ) async {
    final uri = action.request.url;
    if (uri == null) return false;
    if (_allowed(uri) ||
        isAllowedProviderLoginHttpUri(uri, widget.login.allowedHosts)) {
      await controller.loadUrl(urlRequest: action.request);
    } else {
      await _openExternal(uri);
    }
    return false;
  }

  Future<void> _prepareWebView({bool waitForDisposal = false}) async {
    if (waitForDisposal) await WidgetsBinding.instance.endOfFrame;
    try {
      await resetProviderLoginWebViewSession(widget.login);
    } catch (_) {
      if (!mounted || _isClosing) return;
      setState(() {
        _stage = _LoginStage.interactive;
        _isPageLoading = false;
        _error = AppLocalizations.of(context).providerLoginSessionResetFailed;
      });
      return;
    }
    if (!mounted || _isClosing) return;
    setState(() {
      _stage = _LoginStage.interactive;
      _webViewGeneration += 1;
      _startedAt = DateTime.now();
      _isPageLoading = true;
      _error = null;
    });
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(
      const Duration(seconds: 1),
      (_) => unawaited(_checkCapture()),
    );
  }

  Future<void> _checkCapture() async {
    final controller = _controller;
    if (_isChecking ||
        _isClosing ||
        _stage != _LoginStage.interactive ||
        controller == null ||
        _isPageLoading ||
        _error != null) {
      return;
    }
    final startedAt = _startedAt;
    if (startedAt != null &&
        DateTime.now().difference(startedAt).inSeconds >
            widget.login.timeoutSeconds) {
      _pollTimer?.cancel();
      setState(() {
        _error = AppLocalizations.of(context).providerLoginTimedOut;
      });
      return;
    }
    _isChecking = true;
    try {
      final currentUrl = await controller.getUrl();
      if (!mounted || currentUrl == null) return;
      final cookiesByUrl = await _readCookies(controller);
      final storageByOrigin = await _readLocalStorage(controller, currentUrl);
      if (!mounted ||
          !isProviderLoginCaptureComplete(
            login: widget.login,
            cookiesByUrl: cookiesByUrl,
            localStorageByOrigin: storageByOrigin,
          )) {
        return;
      }
      final payloadCookies = buildProviderLoginCookiePayloads(
        widget.login,
        cookiesByUrl,
      );
      final payloadStorage = buildProviderLoginLocalStoragePayloads(
        widget.login,
        storageByOrigin,
      );
      final signature = jsonEncode(<String, dynamic>{
        'cookies': payloadCookies.map((item) => item.toJson()).toList(),
        'local_storage': payloadStorage.map((item) => item.toJson()).toList(),
      });
      if (signature == _lastCaptureSignature) return;
      _lastCaptureSignature = signature;
      _pollTimer?.cancel();
      final api = ref.read(providerLoginApiProvider);
      setState(() => _stage = _LoginStage.validating);
      final session = await api.createSession(
        providerKey: widget.providerKey,
        cookies: payloadCookies,
        localStorage: payloadStorage,
      );
      if (!mounted || _isClosing) {
        await _discardSession(api, session);
        return;
      }
      await _close(session);
    } catch (error) {
      if (!mounted || _isClosing) return;
      final l10n = AppLocalizations.of(context);
      setState(() {
        _stage = _LoginStage.interactive;
        _error = apiErrorMessage(
          error,
          fallback: l10n.providerLoginFailed,
          l10n: l10n,
        );
      });
      _pollTimer?.cancel();
    } finally {
      _isChecking = false;
    }
  }

  Future<void> _discardSession(
    ProviderLoginApi api,
    ProviderLoginSessionDto session,
  ) async {
    try {
      await api.deleteSession(session.id);
    } catch (_) {
      // 未消费会话在服务端自动过期。
    }
  }

  Future<void> _focusLoginPanel() async {
    if (_isFocusingLoginPanel) return;
    _isFocusingLoginPanel = true;
    try {
      for (var attempt = 0; attempt < 10; attempt += 1) {
        final controller = _controller;
        if (!mounted || _isClosing || controller == null) return;
        final result = await controller.evaluateJavascript(
          source: _desktopLoginFocusScript,
        );
        if (result == true || result == 'true') return;
        await Future<void>.delayed(const Duration(milliseconds: 300));
      }
    } catch (_) {
      return;
    } finally {
      _isFocusingLoginPanel = false;
    }
  }

  Future<Map<String, Map<String, String>>> _readCookies(
    InAppWebViewController controller,
  ) async {
    final result = <String, Map<String, String>>{};
    for (final capture in widget.login.cookieCaptures) {
      final cookies = await CookieManager.instance().getCookies(
        url: WebUri(capture.url),
        webViewController: controller,
      );
      result[capture.url] = selectProviderLoginCookies(
        cookies.map((cookie) => (cookie.name, cookie.value)),
        capture.captureNames,
      );
    }
    return result;
  }

  Future<Map<String, Map<String, String>>> _readLocalStorage(
    InAppWebViewController controller,
    Uri currentUrl,
  ) async {
    final result = <String, Map<String, String>>{};
    for (final capture in widget.login.localStorageCaptures) {
      final origin = Uri.tryParse(capture.origin);
      if (origin == null || !_sameOrigin(origin, currentUrl)) continue;
      final raw = await controller.evaluateJavascript(
        source: _localStorageSnapshotScript,
      );
      result[capture.origin] = decodeProviderLoginLocalStorage(raw);
    }
    return result;
  }

  bool _sameOrigin(Uri a, Uri b) =>
      a.scheme == b.scheme && a.host == b.host && a.port == b.port;

  Future<void> _clearLoginData() async {
    final controller = _controller;
    try {
      for (final capture in widget.login.cookieCaptures) {
        await CookieManager.instance().deleteCookies(
          url: WebUri(capture.url),
          webViewController: controller,
        );
      }
      final currentUrl = await controller?.getUrl();
      if (currentUrl != null &&
          widget.login.localStorageCaptures.any((capture) {
            final origin = Uri.tryParse(capture.origin);
            return origin != null && _sameOrigin(origin, currentUrl);
          })) {
        await controller?.evaluateJavascript(
          source: 'localStorage.clear(); sessionStorage.clear();',
        );
      }
    } catch (_) {
      // 关闭页时尽力清理，不阻塞退出。
    }
  }

  Future<void> _close([ProviderLoginSessionDto? session]) async {
    if (_isClosing) return;
    _isClosing = true;
    _pollTimer?.cancel();
    unawaited(_clearLoginData());
    if (!mounted) return;
    setState(() => _allowPop = true);
    await Future<void>.delayed(Duration.zero);
    if (!mounted) return;
    Navigator.of(context).pop(session);
  }

  void _retry() {
    if (!_canRetry) return;
    _pollTimer?.cancel();
    setState(() {
      _controller = null;
      _stage = _LoginStage.preparing;
      _error = null;
      _isPageLoading = true;
      _progress = 0;
      _startedAt = null;
      _lastCaptureSignature = null;
    });
    unawaited(_prepareWebView(waitForDisposal: true));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final uri = Uri.tryParse(widget.login.startUrl);
    if (uri == null ||
        !isAllowedProviderLoginUri(uri, widget.login.allowedHosts)) {
      return Scaffold(
        appBar: AppBar(
          title: Text(l10n.providerLoginTitle(widget.displayName)),
        ),
        body: Center(child: Text(l10n.providerLoginUnavailable)),
      );
    }

    return PopScope(
      canPop: _allowPop,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_close());
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.providerLoginTitle(widget.displayName)),
          leading: IconButton(
            tooltip: l10n.commonClose,
            onPressed: _isClosing ? null : () => unawaited(_close()),
            icon: const Icon(Icons.close_rounded),
          ),
          actions: [
            IconButton(
              tooltip: l10n.commonRetry,
              onPressed: _canRetry ? _retry : null,
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(2),
            child: _progress < 1
                ? LinearProgressIndicator(
                    value: _progress > 0 ? _progress : null,
                  )
                : const SizedBox(height: 2),
          ),
        ),
        body: Stack(
          children: [
            if (_stage == _LoginStage.preparing)
              const Positioned.fill(child: Center(child: AppInlineSpinner()))
            else if (_error == null)
              InAppWebView(
                key: ValueKey(_webViewGeneration),
                initialUrlRequest: URLRequest(
                  url: WebUri(widget.login.startUrl),
                ),
                initialSettings: InAppWebViewSettings(
                  incognito: defaultTargetPlatform == TargetPlatform.windows,
                  cacheEnabled: false,
                  userAgent: _desktopLoginUserAgent,
                  javaScriptEnabled: true,
                  domStorageEnabled: true,
                  thirdPartyCookiesEnabled: true,
                  javaScriptCanOpenWindowsAutomatically: true,
                  supportMultipleWindows: true,
                  useShouldOverrideUrlLoading: true,
                ),
                onWebViewCreated: (controller) => _controller = controller,
                onLoadStart: (_, _) {
                  if (mounted) {
                    setState(() {
                      _isPageLoading = true;
                      _progress = 0;
                    });
                  }
                },
                onProgressChanged: (_, progress) {
                  if (mounted) setState(() => _progress = progress / 100);
                },
                onLoadStop: (_, _) {
                  if (mounted) setState(() => _isPageLoading = false);
                  unawaited(_focusLoginPanel());
                  unawaited(_checkCapture());
                },
                shouldOverrideUrlLoading: _shouldOverrideUrlLoading,
                onCreateWindow: _onCreateWindow,
                onReceivedError: (_, request, error) {
                  if (request.isForMainFrame == true &&
                      error.type != WebResourceErrorType.CANCELLED &&
                      _stage != _LoginStage.validating &&
                      mounted) {
                    setState(() {
                      _error = l10n.providerLoginPageLoadFailed;
                      _isPageLoading = false;
                    });
                  }
                },
              ),
            if (_error == null && _stage == _LoginStage.interactive)
              Positioned(
                left: spacing.md,
                right: spacing.md,
                bottom: spacing.md,
                child: IgnorePointer(
                  child: Center(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: context.appColors.surfaceCard.withValues(
                          alpha: 0.94,
                        ),
                        borderRadius: context.appRadius.mdBorder,
                        border: Border.all(
                          color: context.appColors.borderSubtle,
                        ),
                      ),
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: spacing.md,
                          vertical: spacing.sm,
                        ),
                        child: Text(
                          l10n.providerLoginWaitingHint,
                          textAlign: TextAlign.center,
                          style: context.appText.caption,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            if (_stage == _LoginStage.validating)
              Positioned.fill(
                child: ProviderLoginValidatingCard(
                  providerName: widget.displayName,
                ),
              ),
            if (_error != null)
              Positioned.fill(
                child: _ProviderLoginOverlayCard(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _error!,
                        textAlign: TextAlign.center,
                        style: context.appText.body,
                      ),
                      SizedBox(height: spacing.lg),
                      AppButton(
                        label: l10n.commonRetry,
                        onPressed: _canRetry ? _retry : null,
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ProviderLoginOverlayCard extends StatelessWidget {
  const _ProviderLoginOverlayCard({
    this.cardKey,
    this.absorbPointer = false,
    required this.child,
  });

  final Key? cardKey;
  final bool absorbPointer;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    final colors = context.appColors;
    final content = ColoredBox(
      color: colors.mediaOverlayStrong,
      child: Center(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(spacing.lg),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Material(
              key: cardKey,
              color: colors.surfaceCard,
              shape: RoundedRectangleBorder(
                borderRadius: context.appRadius.lgBorder,
                side: BorderSide(color: colors.borderSubtle),
              ),
              child: Padding(padding: EdgeInsets.all(spacing.lg), child: child),
            ),
          ),
        ),
      ),
    );
    return absorbPointer ? AbsorbPointer(child: content) : content;
  }
}

class ProviderLoginValidatingCard extends StatefulWidget {
  const ProviderLoginValidatingCard({super.key, required this.providerName});

  final String providerName;

  @override
  State<ProviderLoginValidatingCard> createState() =>
      _ProviderLoginValidatingCardState();
}

class _ProviderLoginValidatingCardState
    extends State<ProviderLoginValidatingCard> {
  Timer? _slowHintTimer;
  bool _showSlowHint = false;

  @override
  void initState() {
    super.initState();
    _slowHintTimer = Timer(const Duration(seconds: 5), () {
      if (mounted) setState(() => _showSlowHint = true);
    });
  }

  @override
  void dispose() {
    _slowHintTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    return _ProviderLoginOverlayCard(
      cardKey: const Key('provider-login-validating-card'),
      absorbPointer: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(
            width: 32,
            height: 32,
            child: CircularProgressIndicator(
              key: Key('provider-login-validating-indicator'),
              strokeWidth: 3,
            ),
          ),
          SizedBox(height: spacing.md),
          Text(
            l10n.providerLoginValidatingTitle,
            key: const Key('provider-login-validating-title'),
            textAlign: TextAlign.center,
            style: context.appText.subtitle,
          ),
          SizedBox(height: spacing.sm),
          Text(
            _showSlowHint
                ? l10n.providerLoginValidatingSlow(widget.providerName)
                : l10n.providerLoginValidating(widget.providerName),
            key: const Key('provider-login-validating-message'),
            textAlign: TextAlign.center,
            style: context.appText.bodySoft,
          ),
        ],
      ),
    );
  }
}
