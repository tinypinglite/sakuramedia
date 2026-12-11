import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/features/settings/data/media_provider_catalog_api.dart';
import 'package:sakuramedia/features/settings/data/provider_login_api.dart';
import 'package:sakuramedia/features/settings/data/storage_connections_api.dart';
import 'package:sakuramedia/features/settings/pages/provider_login_page.dart';
import 'package:sakuramedia/features/settings/providers/storage_connections_provider.dart';
import 'package:sakuramedia/features/settings/widgets/media_library_editor.dart';
import 'package:sakuramedia/features/settings/widgets/mobile_config_widgets.dart';
import 'package:sakuramedia/features/settings/widgets/provider_config_form.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/forms/app_select_field.dart';
import 'package:sakuramedia/widgets/base/forms/app_text_field.dart';
import 'package:sakuramedia/widgets/base/forms/form_submit_state.dart';
import 'package:sakuramedia/widgets/base/overlays/app_modal_dismiss_controller.dart';

Future<StorageConnectionDto?> showStorageConnectionEditor(
  BuildContext context, {
  required bool mobile,
  required List<StorageProviderCatalogDto> providers,
  StorageConnectionDto? initialConnection,
}) {
  return showSettingsEditorModal<StorageConnectionDto>(
    context,
    mobile: mobile,
    mobileHeightFactor: 0.78,
    builder: (dismissController) => _StorageConnectionEditor(
      mobile: mobile,
      providers: providers,
      initialConnection: initialConnection,
      dismissController: dismissController,
    ),
  );
}

class _StorageConnectionEditor extends ConsumerStatefulWidget {
  const _StorageConnectionEditor({
    required this.mobile,
    required this.providers,
    required this.initialConnection,
    required this.dismissController,
  });

  final bool mobile;
  final List<StorageProviderCatalogDto> providers;
  final StorageConnectionDto? initialConnection;
  final AppModalDismissController dismissController;

  @override
  ConsumerState<_StorageConnectionEditor> createState() =>
      _StorageConnectionEditorState();
}

class _StorageConnectionEditorState
    extends ConsumerState<_StorageConnectionEditor>
    with FormSubmitState<_StorageConnectionEditor> {
  final TextEditingController _nameController = TextEditingController();
  late String _providerKey;
  late ProviderConfigFormController _configController;
  late final ProviderLoginApi _providerLoginApi;
  ProviderLoginSessionDto? _loginSession;
  bool _manualMode = false;
  bool _openingWebLogin = false;
  bool _savedSuccessfully = false;

  bool get _isEdit => widget.initialConnection != null;

  @override
  bool get usesMobileFormValidation => widget.mobile;

  bool get _webLoginSupported =>
      !kIsWeb && defaultTargetPlatform != TargetPlatform.linux;

  StorageProviderCatalogDto? get _selectedProvider {
    for (final p in widget.providers) {
      if (p.providerKey == _providerKey) return p;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    _providerLoginApi = ref.read(providerLoginApiProvider);
    final initial = widget.initialConnection;
    _nameController.text = initial?.name ?? '';
    _providerKey =
        initial?.providerKey ??
        (widget.providers.isNotEmpty ? widget.providers.first.providerKey : '');
    _manualMode = !_webLoginSupported;
    _configController = _buildConfigController(initial?.connectionConfig);
  }

  @override
  void dispose() {
    final unconsumedSessionId = _savedSuccessfully ? null : _loginSession?.id;
    if (unconsumedSessionId != null && unconsumedSessionId.isNotEmpty) {
      _providerLoginApi.deleteSession(unconsumedSessionId).catchError((_) {});
    }
    _nameController.dispose();
    _configController.dispose();
    super.dispose();
  }

  ProviderConfigFormController _buildConfigController(
    Map<String, dynamic>? initialValues,
  ) {
    return ProviderConfigFormController(
      fields:
          _selectedProvider?.connectionConfigFields ??
          const <ProviderConfigFieldDto>[],
      initialConfig: initialValues ?? const <String, dynamic>{},
    );
  }

  void _discardPendingLoginSession() {
    final sessionId = _loginSession?.id;
    if (sessionId != null && sessionId.isNotEmpty) {
      _providerLoginApi.deleteSession(sessionId).catchError((_) {});
    }
  }

  Future<void> _openWebLogin() async {
    if (_openingWebLogin) return;
    final provider = _selectedProvider;
    final loginSpec = provider?.connectionLogin;
    if (provider == null || loginSpec == null || !_webLoginSupported) return;
    setState(() => _openingWebLogin = true);
    try {
      final session = await ref.read(providerLoginLauncherProvider)(
        context,
        provider.asLoginProviderDto(),
      );
      if (!mounted) {
        if (session != null && session.id.isNotEmpty) {
          _providerLoginApi.deleteSession(session.id).catchError((_) {});
        }
        return;
      }
      if (session == null) return;
      final previousId = _loginSession?.id;
      if (previousId != null &&
          previousId.isNotEmpty &&
          previousId != session.id) {
        _providerLoginApi.deleteSession(previousId).catchError((_) {});
      }
      setState(() {
        _loginSession = session;
        _manualMode = false;
      });
    } finally {
      if (mounted) setState(() => _openingWebLogin = false);
    }
  }

  Future<void> _submit() async {
    if (isSubmitting || !validateForm()) return;
    final l10n = AppLocalizations.of(context);
    final name = _nameController.text.trim();
    final provider = _selectedProvider;
    final hasWebLogin = provider?.connectionLogin != null;
    if (!_isEdit && hasWebLogin && !_manualMode && _loginSession == null) {
      showToast(
        l10n.storageConnectionLoginRequired,
        tone: AppToastTone.warning,
      );
      return;
    }
    final loginManagedKeys = hasWebLogin
        ? provider!.connectionLogin!.managedConfigKeys.toSet()
        : const <String>{};
    final skipHiddenLoginFields =
        hasWebLogin && (_loginSession != null || (_isEdit && !_manualMode));
    final config = _configController.toSparseProviderConfig(
      isEditing: _isEdit,
      excludedKeys: skipHiddenLoginFields ? loginManagedKeys : const <String>{},
      initialConfig:
          widget.initialConnection?.connectionConfig ??
          const <String, dynamic>{},
    );

    setSubmitting(true);
    try {
      final StorageConnectionDto saved;
      if (_isEdit) {
        saved = await ref
            .read(storageConnectionsProvider.notifier)
            .updateConnection(
              connectionId: widget.initialConnection!.id,
              payload: UpdateStorageConnectionPayload(
                name: name,
                connectionConfig: config.isEmpty && _loginSession == null
                    ? null
                    : config,
                authSessionId: _loginSession?.id,
              ),
            );
      } else {
        saved = await ref
            .read(storageConnectionsProvider.notifier)
            .create(
              CreateStorageConnectionPayload(
                name: name,
                providerKey: _providerKey,
                connectionConfig: config,
                authSessionId: _loginSession?.id,
              ),
            );
      }
      _savedSuccessfully = true;
      if (!mounted) return;
      showToast(l10n.commonSaved, tone: AppToastTone.success);
      Navigator.of(context).pop(saved);
    } catch (error) {
      if (!mounted) return;
      showToast(
        apiErrorMessage(
          error,
          fallback: l10n.storageConnectionSaveFailed,
          l10n: l10n,
        ),
        tone: AppToastTone.error,
      );
    } finally {
      if (mounted) setSubmitting(false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final provider = _selectedProvider;
    final hasWebLogin = provider?.connectionLogin != null;
    final managedKeys = hasWebLogin
        ? provider!.connectionLogin!.managedConfigKeys.toSet()
        : const <String>{};
    final excludedKeys = (!hasWebLogin || _manualMode)
        ? const <String>{}
        : managedKeys;
    final hasVisibleFields =
        provider != null &&
        provider.connectionConfigFields.any(
          (field) => !field.readOnly && !excludedKeys.contains(field.key),
        );

    return SettingsEditorFormSheet(
      mobile: widget.mobile,
      formKey: formKey,
      title: _isEdit
          ? l10n.storageConnectionEditTitle
          : l10n.storageConnectionCreateTitle,
      isSubmitting: isSubmitting,
      dismissController: widget.dismissController,
      onSubmit: _submit,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppTextField(
            controller: _nameController,
            label: l10n.storageConnectionNameLabel,
            enabled: !isSubmitting,
            autovalidateMode: autovalidateMode,
            validator: (value) => value == null || value.trim().isEmpty
                ? l10n.storageConnectionNameRequired
                : null,
          ),
          SizedBox(height: spacing.md),
          AppSelectField<String>(
            label: l10n.storageConnectionProviderLabel,
            value: _providerKey.isEmpty ? null : _providerKey,
            items: [
              for (final item in widget.providers)
                DropdownMenuItem<String>(
                  value: item.providerKey,
                  child: Text(item.displayName),
                ),
              if (_providerKey.isNotEmpty &&
                  !widget.providers.any((p) => p.providerKey == _providerKey))
                DropdownMenuItem<String>(
                  value: _providerKey,
                  child: Text(
                    widget.initialConnection?.providerDisplayName ??
                        _providerKey,
                  ),
                ),
            ],
            onChanged: (!_isEdit && !isSubmitting)
                ? (next) {
                    if (next == null || next == _providerKey) return;
                    _discardPendingLoginSession();
                    _configController.dispose();
                    setState(() {
                      _providerKey = next;
                      _loginSession = null;
                      _manualMode = !_webLoginSupported;
                      _configController = _buildConfigController(null);
                    });
                  }
                : null,
          ),
          if (hasWebLogin && provider != null) ...[
            SizedBox(height: spacing.md),
            MediaProviderLoginCard(
              provider: provider.asLoginProviderDto(),
              session: _loginSession,
              manualMode: _manualMode,
              allowWebLogin: _webLoginSupported,
              isBusy: isSubmitting || _openingWebLogin,
              onLogin: _openWebLogin,
              onUseManual: () {
                if (!_manualMode) _discardPendingLoginSession();
                setState(() {
                  _manualMode = !_manualMode;
                  if (_manualMode) _loginSession = null;
                });
              },
            ),
          ],
          if (hasVisibleFields) ...[
            SizedBox(height: spacing.md),
            ProviderConfigFormFields(
              controller: _configController,
              enabled: !isSubmitting,
              autovalidateMode: autovalidateMode,
              isEditing: _isEdit,
              fieldSpacing: spacing.md,
              excludedKeys: excludedKeys,
            ),
          ],
        ],
      ),
    );
  }
}
