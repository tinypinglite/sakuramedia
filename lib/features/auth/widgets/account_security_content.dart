import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/format/updated_at_label.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/features/auth/data/account_dto.dart';
import 'package:sakuramedia/features/auth/providers/account_profile_provider.dart';
import 'package:sakuramedia/features/auth/widgets/api_key_generate_panel.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_button.dart';
import 'package:sakuramedia/widgets/base/actions/app_icon_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_confirm_dialog.dart';
import 'package:sakuramedia/widgets/base/feedback/app_empty_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_error_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_inline_spinner.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/forms/app_password_field.dart';
import 'package:sakuramedia/widgets/base/forms/app_text_field.dart';
import 'package:sakuramedia/widgets/base/interaction/refresh/app_page_refresh_scope.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_content_card.dart';
import 'package:sakuramedia/widgets/base/overlays/app_adaptive_modal.dart';
import 'package:skeletonizer/skeletonizer.dart';

/// 账号安全设置：桌面分类页与移动子页共用业务逻辑和表单状态。
class AccountSecurityContent extends ConsumerStatefulWidget {
  const AccountSecurityContent({
    super.key,
    required this.mobile,
    this.active = true,
  });

  final bool mobile;
  final bool active;

  @override
  ConsumerState<AccountSecurityContent> createState() =>
      _AccountSecurityContentState();
}

class _AccountSecurityContentState
    extends ConsumerState<AccountSecurityContent> {
  final _usernameFormKey = GlobalKey<FormState>();
  final _passwordFormKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _currentPasswordController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _hasAttemptedUsernameSubmit = false;
  bool _hasAttemptedPasswordSubmit = false;
  bool _hasSyncedInitialUsername = false;
  bool _isSubmittingPassword = false;

  CrossAxisAlignment get _sectionAlignment =>
      widget.mobile ? CrossAxisAlignment.stretch : CrossAxisAlignment.start;

  AutovalidateMode? _autovalidateMode(bool attempted) => widget.mobile
      ? (attempted
            ? AutovalidateMode.onUserInteraction
            : AutovalidateMode.disabled)
      : null;

  @override
  void dispose() {
    _usernameController.dispose();
    _currentPasswordController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final profileState = ref.watch(accountProfileProvider);
    if (!_hasSyncedInitialUsername && profileState.account != null) {
      _hasSyncedInitialUsername = true;
      _usernameController.text = profileState.account!.username;
    }
    final spacing = context.appSpacing;
    final cards = [
      _buildAccountCard(context, profileState),
      _buildPasswordCard(context),
      _ApiKeysCard(mobile: widget.mobile),
    ];

    if (widget.mobile) {
      return ListView.separated(
        key: const Key('mobile-settings-account-security'),
        padding: EdgeInsets.only(
          top: spacing.md,
          bottom: spacing.lg + MediaQuery.paddingOf(context).bottom,
        ),
        itemCount: cards.length,
        separatorBuilder: (_, _) => SizedBox(height: spacing.xl),
        itemBuilder: (_, index) => cards[index],
      );
    }

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: spacing.xl,
      children: cards,
    );
    return widget.active
        ? AppPageRefreshScope(onRefresh: _refresh, child: content)
        : content;
  }

  Widget _buildAccountCard(
    BuildContext context,
    AccountProfileState profileState,
  ) {
    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);
    final account = profileState.account;
    final showSkeleton = profileState.isLoading && account == null;
    final displayAccount = showSkeleton
        ? AccountDto(
            username: BoneMock.words(1),
            createdAt: null,
            lastLoginAt: null,
          )
        : account;
    final canSubmit =
        !profileState.isLoading && !profileState.isSaving && account != null;
    final autovalidate = _autovalidateMode(_hasAttemptedUsernameSubmit);

    return _sectionCard(
      context,
      mobile: widget.mobile,
      mobileKey: const Key('mobile-account-card'),
      title: widget.mobile ? l10n.accountTitle : l10n.accountProfileTitle,
      child: AppSkeletonizer(
        enabled: showSkeleton,
        child: Column(
          crossAxisAlignment: _sectionAlignment,
          children: [
            if (profileState.errorMessage != null && account == null)
              AppErrorState(
                title: l10n.errorAccountProfileLoadFailed,
                message: profileState.errorMessage!,
                variant: AppStatePanelVariant.section,
                retryKey: widget.mobile
                    ? const Key('mobile-account-retry-button')
                    : const Key('configuration-username-retry-button'),
                onRetry: () => ref.read(accountProfileProvider.notifier).load(),
              )
            else ...[
              if (!widget.mobile)
                Text(
                  l10n.accountUsernameHelpDesktop,
                  style: context.appText.captionMuted,
                ),
              if (displayAccount != null) ...[
                if (!widget.mobile) SizedBox(height: spacing.lg),
                _buildAccountSummary(context, displayAccount),
              ],
              SizedBox(height: spacing.lg),
              Form(
                key: _usernameFormKey,
                autovalidateMode: autovalidate ?? AutovalidateMode.disabled,
                child: Column(
                  crossAxisAlignment: _sectionAlignment,
                  children: [
                    AppTextField(
                      fieldKey: widget.mobile
                          ? const Key('mobile-account-username-field')
                          : const Key('configuration-username-field'),
                      controller: _usernameController,
                      label: l10n.accountUsername,
                      hintText: l10n.accountUsernameHint,
                      helperText: widget.mobile
                          ? l10n.accountUsernameHelpMobile
                          : null,
                      enabled: !profileState.isSaving,
                      autovalidateMode: autovalidate,
                      validator: (value) => (value?.trim().isEmpty ?? true)
                          ? l10n.errorUsernameRequired
                          : null,
                      textInputAction: TextInputAction.done,
                      onFieldSubmitted: (_) => _submitUsername(),
                    ),
                    if (profileState.errorMessage != null &&
                        account != null) ...[
                      SizedBox(height: spacing.sm),
                      Text(
                        profileState.errorMessage!,
                        key: widget.mobile
                            ? const Key('mobile-account-username-error-text')
                            : const Key('configuration-username-error-text'),
                        style: context.appText.captionError,
                      ),
                    ],
                    SizedBox(height: spacing.lg),
                    _sectionAction(
                      widget.mobile,
                      AppButton(
                        key: widget.mobile
                            ? const Key('mobile-account-username-submit-button')
                            : const Key('configuration-username-submit-button'),
                        label: l10n.accountSaveUsername,
                        variant: AppButtonVariant.primary,
                        isLoading: profileState.isSaving,
                        onPressed: canSubmit ? _submitUsername : null,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildAccountSummary(BuildContext context, AccountDto account) {
    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);
    final entries = [
      (
        widget.mobile ? l10n.accountUsername : l10n.accountCurrentUsername,
        account.username,
      ),
      (
        l10n.accountCreatedAt,
        formatUpdatedAtLabel(account.createdAt) ?? l10n.commonUnknown,
      ),
      (
        l10n.accountLastLogin,
        formatUpdatedAtLabel(account.lastLoginAt) ?? l10n.commonUnknown,
      ),
    ];

    if (widget.mobile) {
      return Column(
        spacing: spacing.sm,
        children: [
          for (final (label, value) in entries)
            Row(
              spacing: spacing.md,
              children: [
                Text(label, style: context.appText.captionMuted),
                Expanded(
                  child: Text(
                    value,
                    key: Key('mobile-account-summary-$label'),
                    textAlign: TextAlign.end,
                    overflow: TextOverflow.ellipsis,
                    style: context.appText.caption.copyWith(
                      fontWeight: FontWeight.w500,
                      color: context.appTextPalette.primary,
                    ),
                  ),
                ),
              ],
            ),
          Padding(
            padding: EdgeInsets.only(top: spacing.xs),
            child: Divider(height: 1, color: context.appColors.divider),
          ),
        ],
      );
    }

    return Wrap(
      spacing: spacing.md,
      runSpacing: spacing.sm,
      children: [
        for (final (label, value) in entries)
          Container(
            key: Key('configuration-account-profile-$label'),
            padding: EdgeInsets.symmetric(
              horizontal: spacing.md,
              vertical: spacing.sm,
            ),
            decoration: BoxDecoration(
              color: context.appColors.surfaceMuted,
              borderRadius: context.appRadius.smBorder,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              spacing: spacing.xs,
              children: [
                Text(label, style: context.appText.captionMuted),
                Text(value, style: context.appText.bodyMid),
              ],
            ),
          ),
      ],
    );
  }

  Future<void> _submitUsername() async {
    if (ref.read(accountProfileProvider).isSaving) return;
    if (widget.mobile) FocusScope.of(context).unfocus();
    if (!_hasAttemptedUsernameSubmit) {
      setState(() => _hasAttemptedUsernameSubmit = true);
    }
    if (!(_usernameFormKey.currentState?.validate() ?? false)) return;
    final saved = await ref
        .read(accountProfileProvider.notifier)
        .saveUsername(_usernameController.text);
    if (!mounted) return;
    final state = ref.read(accountProfileProvider);
    if (saved) {
      _usernameController.text = state.account?.username ?? '';
      showToast(
        AppLocalizations.of(context).accountUsernameUpdated,
        tone: AppToastTone.success,
      );
      return;
    }
    final message = state.errorMessage;
    if (message != null && message.isNotEmpty) showToast(message);
  }

  Widget _buildPasswordCard(BuildContext context) {
    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);
    final gap = widget.mobile ? spacing.md : spacing.lg;
    final keyPrefix = widget.mobile
        ? 'mobile-account-password'
        : 'configuration-password';
    final autovalidate = _autovalidateMode(_hasAttemptedPasswordSubmit);

    return _sectionCard(
      context,
      mobile: widget.mobile,
      mobileKey: const Key('mobile-account-password-card'),
      title: l10n.accountChangePasswordTitle,
      child: Form(
        key: _passwordFormKey,
        autovalidateMode: autovalidate ?? AutovalidateMode.disabled,
        child: Column(
          crossAxisAlignment: _sectionAlignment,
          spacing: gap,
          children: [
            Text(
              l10n.accountChangePasswordNotice,
              style: context.appText.captionMuted,
            ),
            AppPasswordField(
              fieldKey: Key('$keyPrefix-current-field'),
              controller: _currentPasswordController,
              label: l10n.accountCurrentPassword,
              enabled: !_isSubmittingPassword,
              autovalidateMode: autovalidate,
              validator: (value) => (value?.trim().isEmpty ?? true)
                  ? l10n.accountCurrentPasswordRequired
                  : null,
              textInputAction: TextInputAction.next,
            ),
            AppPasswordField(
              fieldKey: Key('$keyPrefix-new-field'),
              controller: _newPasswordController,
              label: l10n.accountNewPassword,
              enabled: !_isSubmittingPassword,
              autovalidateMode: autovalidate,
              validator: (value) {
                final next = value?.trim() ?? '';
                if (next.isEmpty) return l10n.accountNewPasswordRequired;
                if (next == _currentPasswordController.text.trim()) {
                  return l10n.accountNewPasswordSameAsCurrent;
                }
                return null;
              },
              textInputAction: TextInputAction.next,
            ),
            AppPasswordField(
              fieldKey: Key('$keyPrefix-confirm-field'),
              controller: _confirmPasswordController,
              label: l10n.accountConfirmNewPassword,
              enabled: !_isSubmittingPassword,
              autovalidateMode: autovalidate,
              validator: (value) {
                final confirm = value?.trim() ?? '';
                if (confirm.isEmpty) {
                  return l10n.accountConfirmPasswordRequired;
                }
                if (confirm != _newPasswordController.text.trim()) {
                  return l10n.accountPasswordMismatch;
                }
                return null;
              },
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _submitPassword(),
            ),
            Padding(
              padding: EdgeInsets.only(top: widget.mobile ? spacing.xs : 0),
              child: widget.mobile
                  ? AppButton(
                      key: const Key('mobile-account-password-submit-button'),
                      label: l10n.accountConfirmChange,
                      variant: AppButtonVariant.primary,
                      isLoading: _isSubmittingPassword,
                      onPressed: _isSubmittingPassword ? null : _submitPassword,
                    )
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      spacing: spacing.md,
                      children: [
                        AppButton(
                          key: const Key('configuration-password-reset-button'),
                          onPressed: _isSubmittingPassword
                              ? null
                              : _resetPassword,
                          label: l10n.accountReset,
                        ),
                        AppButton(
                          key: const Key(
                            'configuration-password-submit-button',
                          ),
                          onPressed: _submitPassword,
                          label: l10n.accountChangePasswordTitle,
                          variant: AppButtonVariant.primary,
                          isLoading: _isSubmittingPassword,
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _submitPassword() async {
    if (_isSubmittingPassword) return;
    if (widget.mobile) FocusScope.of(context).unfocus();
    if (!_hasAttemptedPasswordSubmit) {
      setState(() => _hasAttemptedPasswordSubmit = true);
    }
    if (!(_passwordFormKey.currentState?.validate() ?? false)) return;
    setState(() => _isSubmittingPassword = true);
    try {
      final accountApi = ref.read(accountApiProvider);
      final cachedName = ref
          .read(accountProfileProvider)
          .account
          ?.username
          .trim();
      final username = (cachedName != null && cachedName.isNotEmpty)
          ? cachedName
          : (await accountApi.getAccount()).username.trim();
      final nextPassword = _newPasswordController.text.trim();
      await accountApi.changePassword(
        currentPassword: _currentPasswordController.text.trim(),
        newPassword: nextPassword,
      );
      try {
        await ref
            .read(authApiProvider)
            .login(username: username, password: nextPassword);
      } catch (_) {
        if (!mounted) return;
        showToast(
          AppLocalizations.of(context).accountPasswordChangedReloginFailed,
          tone: AppToastTone.error,
        );
        return;
      }
      if (!mounted) return;
      showToast(
        AppLocalizations.of(context).accountPasswordChangedRelogin,
        tone: AppToastTone.success,
      );
      await context.logOut();
    } catch (error) {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      showToast(
        apiErrorMessage(
          error,
          fallback: l10n.errorChangePasswordFailed,
          l10n: l10n,
        ),
        tone: AppToastTone.error,
      );
    } finally {
      if (mounted) setState(() => _isSubmittingPassword = false);
    }
  }

  void _resetPassword() {
    if (_isSubmittingPassword) return;
    _passwordFormKey.currentState?.reset();
    _currentPasswordController.clear();
    _newPasswordController.clear();
    _confirmPasswordController.clear();
  }

  Future<void> _refresh() async {
    if (_isSubmittingPassword || ref.read(accountProfileProvider).isSaving) {
      return;
    }
    await ref.read(accountProfileProvider.notifier).load();
  }
}

Widget _sectionCard(
  BuildContext context, {
  required bool mobile,
  required Key mobileKey,
  required String title,
  required Widget child,
}) {
  final spacing = context.appSpacing;
  return AppContentCard(
    key: mobile ? mobileKey : null,
    title: title,
    padding: EdgeInsets.all(mobile ? spacing.md : spacing.lg),
    headerBottomSpacing: mobile ? null : spacing.md,
    child: child,
  );
}

Widget _sectionAction(bool mobile, Widget button) =>
    mobile ? button : Align(alignment: Alignment.centerRight, child: button);

class _ApiKeysCard extends ConsumerWidget {
  const _ApiKeysCard({required this.mobile});

  final bool mobile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);
    final asyncKeys = ref.watch(apiKeysProvider);
    final keys = asyncKeys.value ?? const <ApiKeyDto>[];

    return _sectionCard(
      context,
      mobile: mobile,
      mobileKey: const Key('mobile-account-apikeys-card'),
      title: l10n.apiKeysTitle,
      child: Column(
        crossAxisAlignment: mobile
            ? CrossAxisAlignment.stretch
            : CrossAxisAlignment.start,
        children: [
          Text(l10n.apiKeysDescription, style: context.appText.captionMuted),
          SizedBox(height: mobile ? spacing.md : spacing.lg),
          if (asyncKeys.isLoading && !asyncKeys.hasValue)
            Center(
              child: Padding(
                padding: EdgeInsets.symmetric(
                  vertical: mobile ? spacing.lg : 0,
                ),
                child: const AppInlineSpinner(),
              ),
            )
          else if (asyncKeys.hasError && !asyncKeys.hasValue)
            AppErrorState(
              title: l10n.apiKeysTitle,
              message: apiErrorMessage(
                asyncKeys.error!,
                fallback: l10n.errorApiKeysLoadFailed,
                l10n: l10n,
              ),
              variant: AppStatePanelVariant.section,
              retryKey: mobile
                  ? const Key('mobile-account-apikeys-retry-button')
                  : const Key('configuration-api-keys-retry-button'),
              onRetry: () => ref.invalidate(apiKeysProvider),
            )
          else if (keys.isEmpty)
            AppEmptyState.section(
              icon: Icons.key_off_outlined,
              message: l10n.apiKeysEmpty,
            )
          else
            Column(
              children: [
                for (var i = 0; i < keys.length; i++) ...[
                  if (i > 0)
                    Divider(height: 1, color: context.appColors.divider),
                  _buildApiKeyRow(context, ref, keys[i]),
                ],
              ],
            ),
          SizedBox(height: spacing.lg),
          _sectionAction(
            mobile,
            AppButton(
              key: mobile
                  ? const Key('mobile-account-apikeys-create-button')
                  : const Key('configuration-api-keys-create-button'),
              label: l10n.apiKeysGenerate,
              variant: AppButtonVariant.secondary,
              icon: const Icon(Icons.add_rounded),
              onPressed: () => _openGeneratePanel(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildApiKeyRow(BuildContext context, WidgetRef ref, ApiKeyDto key) {
    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);
    final createdAt = formatUpdatedAtLabel(key.createdAt);
    final lastUsedAt = formatUpdatedAtLabel(key.lastUsedAt);
    final subtitle = [
      key.keyHint,
      if (!mobile && createdAt != null) l10n.apiKeyCreatedAt(createdAt),
      lastUsedAt == null
          ? l10n.apiKeyNeverUsed
          : l10n.apiKeyLastUsed(lastUsedAt),
    ].join(' · ');

    return Padding(
      padding: EdgeInsets.symmetric(vertical: mobile ? spacing.sm : spacing.md),
      child: Row(
        spacing: spacing.sm,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              spacing: spacing.xs,
              children: [
                Text(
                  key.name.isEmpty ? l10n.apiKeyUnnamed : key.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.appText.bodyMid,
                ),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.appText.captionMuted,
                ),
              ],
            ),
          ),
          AppIconButton(
            key: mobile
                ? Key('mobile-account-apikey-delete-${key.id}')
                : Key('configuration-api-key-delete-${key.id}'),
            icon: const Icon(Icons.delete_outline_rounded),
            tooltip: l10n.commonDelete,
            onPressed: () => _deleteApiKey(context, ref, key),
          ),
        ],
      ),
    );
  }

  Future<void> _openGeneratePanel(BuildContext context) async {
    await showAppAdaptiveModal<void>(
      context: context,
      variant: mobile
          ? AppAdaptiveModalVariant.drawer
          : AppAdaptiveModalVariant.dialog,
      drawerKey: const Key('mobile-api-key-generate-drawer'),
      desktopWidth: context.appComponentTokens.playlistDialogWidth,
      mobileMaxHeightFactor: 0.6,
      builder: (_) =>
          ApiKeyGeneratePanel(keyPrefix: mobile ? 'mobile' : 'configuration'),
    );
  }

  Future<void> _deleteApiKey(
    BuildContext context,
    WidgetRef ref,
    ApiKeyDto key,
  ) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showAppConfirmDialog(
      context,
      title: l10n.apiKeyDeleteTitle,
      message: l10n.apiKeyDeleteMessage(
        key.name.isEmpty ? key.keyHint : key.name,
      ),
      confirmLabel: l10n.commonDelete,
      danger: true,
    );
    if (!confirmed || !context.mounted) return;
    try {
      await ref.read(apiKeysProvider.notifier).delete(key.id);
    } catch (error) {
      if (context.mounted) {
        showToast(
          apiErrorMessage(
            error,
            fallback: l10n.errorApiKeyDeleteFailed,
            l10n: l10n,
          ),
          tone: AppToastTone.error,
        );
      }
    }
  }
}
