import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/features/settings/data/media_libraries_api.dart';
import 'package:sakuramedia/features/settings/data/media_provider_catalog_api.dart';
import 'package:sakuramedia/features/settings/data/provider_login_api.dart';
import 'package:sakuramedia/features/settings/pages/provider_login_page.dart';
import 'package:sakuramedia/features/settings/providers/media_libraries_provider.dart';
import 'package:sakuramedia/features/settings/widgets/media_library_form.dart';
import 'package:sakuramedia/features/settings/widgets/provider_config_form.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/forms/form_submit_state.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_content_card.dart';
import 'package:sakuramedia/widgets/base/overlays/app_adaptive_modal.dart';
import 'package:sakuramedia/widgets/base/overlays/app_bottom_form_sheet.dart';
import 'package:sakuramedia/widgets/base/overlays/app_modal_dismiss_controller.dart';

Future<MediaLibraryDto?> showMediaLibraryEditor(
  BuildContext context, {
  required bool mobile,
  required List<MediaProviderDto> providers,
  MediaLibraryDto? initialLibrary,
}) async {
  final dismissController = AppModalDismissController();
  return showAppAdaptiveModal<MediaLibraryDto>(
    context: context,
    variant: mobile
        ? AppAdaptiveModalVariant.drawer
        : AppAdaptiveModalVariant.dialog,
    drawerKey: const Key('mobile-media-library-editor-drawer'),
    desktopWidth: context.appLayoutTokens.dialogWidthMd,
    desktopInsetPadding: EdgeInsets.symmetric(
      horizontal: context.appLayoutTokens.dialogInsetPadding,
      vertical: context.appLayoutTokens.dialogInsetPadding,
    ),
    mobileHeightFactor: 0.78,
    dismissController: dismissController,
    builder: (_) => _MediaLibraryEditor(
      mobile: mobile,
      providers: providers,
      initialLibrary: initialLibrary,
      dismissController: dismissController,
    ),
  );
}

class MediaProviderLoginCard extends StatelessWidget {
  const MediaProviderLoginCard({
    super.key,
    required this.provider,
    required this.session,
    required this.manualMode,
    this.allowWebLogin = true,
    required this.isBusy,
    required this.onLogin,
    required this.onUseManual,
  });

  final MediaProviderDto provider;
  final ProviderLoginSessionDto? session;
  final bool manualMode;
  final bool allowWebLogin;
  final bool isBusy;
  final VoidCallback onLogin;
  final VoidCallback onUseManual;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final accountLabel = session?.accountLabel;
    final status = session == null
        ? null
        : accountLabel == null || accountLabel.isEmpty
        ? l10n.providerLoginSuccessWithoutAccount
        : l10n.providerLoginSuccess(accountLabel);

    return AppContentCard(
      padding: EdgeInsets.all(spacing.md),
      backgroundColor: context.appColors.noticeSurface,
      borderRadius: context.appRadius.mdBorder,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                manualMode ? Icons.key_rounded : Icons.login_rounded,
                size: context.appComponentTokens.iconSizeMd,
                color: Theme.of(context).colorScheme.primary,
              ),
              SizedBox(width: spacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      session != null
                          ? status!
                          : manualMode
                          ? l10n.providerLoginManualActive
                          : l10n.providerLoginTitle(provider.displayName),
                      key: const Key('media-library-provider-login-status'),
                      style: context.appText.bodyBold,
                    ),
                    SizedBox(height: spacing.xs),
                    Text(
                      manualMode
                          ? l10n.providerLoginManualDescription
                          : l10n.providerLoginDescription,
                      style: context.appText.caption,
                    ),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: spacing.md),
          Wrap(
            spacing: spacing.sm,
            runSpacing: spacing.sm,
            children: [
              if (allowWebLogin && !manualMode)
                AppButton(
                  key: const Key('media-library-provider-login-button'),
                  label: session == null
                      ? l10n.providerLoginAction
                      : l10n.providerLoginAgain,
                  icon: const Icon(Icons.open_in_new_rounded),
                  variant: AppButtonVariant.primary,
                  size: AppButtonSize.small,
                  onPressed: isBusy ? null : onLogin,
                ),
              if (allowWebLogin && !manualMode)
                AppButton(
                  key: const Key('media-library-provider-manual-toggle'),
                  label: l10n.providerLoginUseManual,
                  variant: AppButtonVariant.ghost,
                  size: AppButtonSize.small,
                  onPressed: isBusy ? null : onUseManual,
                )
              else if (allowWebLogin)
                AppButton(
                  key: const Key('media-library-provider-web-login-toggle'),
                  label: l10n.providerLoginUseWeb,
                  variant: AppButtonVariant.secondary,
                  size: AppButtonSize.small,
                  onPressed: isBusy ? null : onLogin,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MediaLibraryEditor extends ConsumerStatefulWidget {
  const _MediaLibraryEditor({
    required this.mobile,
    required this.providers,
    this.initialLibrary,
    this.dismissController,
  });

  final bool mobile;
  final List<MediaProviderDto> providers;
  final MediaLibraryDto? initialLibrary;
  final AppModalDismissController? dismissController;

  @override
  ConsumerState<_MediaLibraryEditor> createState() =>
      _MediaLibraryEditorState();
}

class _MediaLibraryEditorState extends ConsumerState<_MediaLibraryEditor>
    with FormSubmitState<_MediaLibraryEditor> {
  late final TextEditingController _nameController;
  late final FocusNode _nameFocusNode;
  late final ProviderLoginApi _providerLoginApi;
  late String? _selectedProviderKey;
  late ProviderConfigFormController _providerConfigController;
  ProviderLoginSessionDto? _loginSession;
  bool _manualLoginMode = false;
  bool _isOpeningLogin = false;

  bool get _isEditing => widget.initialLibrary != null;

  @override
  bool get usesMobileFormValidation => widget.mobile;

  bool get _webLoginSupported => defaultTargetPlatform != TargetPlatform.linux;

  MediaProviderDto? get _selectedProvider =>
      widget.providers.findByKey(_selectedProviderKey ?? '');

  ProviderLoginDto? get _libraryLogin => _selectedProvider?.libraryLogin;

  Set<String> get _managedLoginKeys =>
      _libraryLogin?.managedConfigKeys.toSet() ?? const <String>{};

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(
      text: widget.initialLibrary?.name ?? '',
    );
    _nameFocusNode = FocusNode();
    _providerLoginApi = ref.read(providerLoginApiProvider);
    _selectedProviderKey =
        widget.initialLibrary?.providerKey ??
        (widget.providers.isEmpty ? null : widget.providers.first.providerKey);
    _manualLoginMode = !_webLoginSupported;
    _providerConfigController = ProviderConfigFormController(
      fields:
          _selectedProvider?.libraryConfigFields ??
          const <ProviderConfigFieldDto>[],
      initialConfig:
          widget.initialLibrary?.providerConfig ?? const <String, dynamic>{},
    );
  }

  @override
  void dispose() {
    _deleteLoginSessionRemotely(_loginSession?.id);
    _nameController.dispose();
    _nameFocusNode.dispose();
    _providerConfigController.dispose();
    super.dispose();
  }

  void _deleteLoginSessionRemotely(String? sessionId) {
    if (sessionId == null) return;
    unawaited(_providerLoginApi.deleteSession(sessionId).catchError((_) {}));
  }

  void _clearLoginSession() {
    final sessionId = _loginSession?.id;
    _loginSession = null;
    _manualLoginMode = !_webLoginSupported;
    _deleteLoginSessionRemotely(sessionId);
  }

  void _selectProvider(String? providerKey) {
    if (providerKey == null ||
        providerKey == _selectedProviderKey ||
        _isEditing) {
      return;
    }
    _providerConfigController.dispose();
    _clearLoginSession();
    final provider = widget.providers.findByKey(providerKey);
    setState(() {
      _selectedProviderKey = providerKey;
      _providerConfigController = ProviderConfigFormController(
        fields:
            provider?.libraryConfigFields ?? const <ProviderConfigFieldDto>[],
      );
    });
  }

  Future<void> _loginProvider() async {
    final provider = _selectedProvider;
    if (provider == null || _isOpeningLogin || !_webLoginSupported) return;
    setState(() => _isOpeningLogin = true);
    try {
      final session = await ref.read(providerLoginLauncherProvider)(
        context,
        provider,
      );
      if (!mounted) {
        _deleteLoginSessionRemotely(session?.id);
        return;
      }
      if (session == null) return;
      final previousId = _loginSession?.id;
      setState(() {
        _loginSession = session;
        _manualLoginMode = false;
      });
      _deleteLoginSessionRemotely(previousId);
    } finally {
      if (mounted) {
        setState(() => _isOpeningLogin = false);
      }
    }
  }

  void _useManualLogin() {
    final sessionId = _loginSession?.id;
    setState(() {
      _loginSession = null;
      _manualLoginMode = true;
    });
    _deleteLoginSessionRemotely(sessionId);
  }

  Future<void> _submit() async {
    if (isSubmitting) return;
    final l10n = AppLocalizations.of(context);
    if (!validateForm() || _selectedProviderKey == null) {
      return;
    }
    final login = _libraryLogin;
    final useManualLogin = login != null && _manualLoginMode;
    final authSessionId = login != null && !useManualLogin
        ? _loginSession?.id
        : null;
    final excludeManagedConfigKeys = login != null && !useManualLogin;
    if (login != null &&
        !useManualLogin &&
        authSessionId == null &&
        !_isEditing) {
      showToast(l10n.providerLoginRequired, tone: AppToastTone.warning);
      return;
    }
    final value = MediaLibraryFormValue.fromControllers(
      nameController: _nameController,
      providerKey: _selectedProviderKey!,
      providerConfigController: _providerConfigController,
      isEditing: _isEditing,
      excludedProviderConfigKeys: excludeManagedConfigKeys
          ? _managedLoginKeys
          : const <String>{},
      authSessionId: authSessionId,
    );
    setSubmitting(true);
    try {
      final library = _isEditing
          ? await ref
                .read(mediaLibrariesProvider.notifier)
                .updateLibrary(
                  libraryId: widget.initialLibrary!.id,
                  payload: _selectedProvider == null
                      ? UpdateMediaLibraryPayload(name: value.name)
                      : value.toUpdatePayload(),
                )
          : await ref
                .read(mediaLibrariesProvider.notifier)
                .create(value.toCreatePayload());
      if (!mounted) return;
      _loginSession = null;
      showToast(
        _isEditing ? l10n.mediaLibraryUpdated : l10n.mediaLibraryCreated,
        tone: AppToastTone.success,
      );
      Navigator.of(context).pop(library);
    } catch (error) {
      if (!mounted) return;
      setSubmitting(false);
      showToast(
        apiErrorMessage(
          error,
          fallback: _isEditing
              ? l10n.mediaLibraryUpdateFailed
              : l10n.mediaLibraryCreateFailed,
          l10n: l10n,
        ),
        tone: AppToastTone.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return widget.mobile ? _buildMobile(context) : _buildDesktop(context);
  }

  Widget _buildMobile(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final provider = _selectedProvider;
    final unavailable = _isEditing && provider == null;
    return AppBottomFormSheet(
      formKey: formKey,
      title: _isEditing ? l10n.mediaLibraryEditTitle : l10n.mediaLibraryAdd,
      subtitle: unavailable ? l10n.mediaLibraryEditSubtitleUnavailable : null,
      submitKey: const Key('mobile-media-library-submit-button'),
      isSubmitting: isSubmitting,
      dismissController: widget.dismissController,
      onSubmit: _submit,
      body: _buildBody(context),
    );
  }

  Widget _buildDesktop(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AppBottomFormSheet.desktop(
      formKey: formKey,
      title: _isEditing ? l10n.mediaLibraryEditTitle : l10n.mediaLibraryAdd,
      body: _buildBody(context),
      isSubmitting: isSubmitting,
      dismissController: widget.dismissController,
      onSubmit: _submit,
    );
  }

  Widget _buildBody(BuildContext context) {
    final spacing = context.appSpacing;
    final provider = _selectedProvider;
    final login = _libraryLogin;
    final managedKeys = _managedLoginKeys;
    final unavailable = _isEditing && provider == null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MediaLibraryFormFields(
          nameController: _nameController,
          nameFocusNode: widget.mobile ? _nameFocusNode : null,
          enabled: !isSubmitting,
          autovalidateMode: autovalidateMode,
          onNameSubmitted: (_) => _submit(),
        ),
        SizedBox(height: spacing.lg),
        if (unavailable)
          MediaLibraryProviderUnavailableNotice(
            providerKey: widget.initialLibrary!.providerKey,
          )
        else
          MediaLibraryProviderSelectField(
            providers: widget.providers,
            value: _selectedProviderKey,
            enabled: !_isEditing && !isSubmitting,
            onChanged: _selectProvider,
          ),
        if (provider != null && login != null) ...[
          SizedBox(height: spacing.lg),
          MediaProviderLoginCard(
            provider: provider,
            session: _loginSession,
            manualMode: _manualLoginMode,
            allowWebLogin: _webLoginSupported,
            isBusy: isSubmitting || _isOpeningLogin,
            onLogin: _loginProvider,
            onUseManual: _useManualLogin,
          ),
          if (_manualLoginMode) ...[
            SizedBox(height: spacing.md),
            ProviderConfigFormFields(
              controller: _providerConfigController,
              enabled: !isSubmitting,
              isEditing: _isEditing,
              onlyKeys: managedKeys,
              autovalidateMode: autovalidateMode,
            ),
          ],
        ],
        if (provider != null && provider.libraryConfigFields.isNotEmpty) ...[
          SizedBox(height: spacing.lg),
          ProviderConfigFormFields(
            controller: _providerConfigController,
            enabled: !isSubmitting,
            isEditing: _isEditing,
            excludedKeys: login == null ? const <String>{} : managedKeys,
            autovalidateMode: autovalidateMode,
          ),
        ],
      ],
    );
  }
}
