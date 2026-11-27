import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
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
import 'package:sakuramedia/widgets/base/forms/form_submit_state.dart';
import 'package:sakuramedia/widgets/base/interaction/refresh/app_page_refresh_scope.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_content_card.dart';
import 'package:sakuramedia/widgets/base/overlays/app_adaptive_modal.dart';
import 'package:skeletonizer/skeletonizer.dart';

/// 账号安全设置：桌面分类页与移动子页共用业务逻辑和表单状态。
class AccountSecurityContent extends ConsumerWidget {
  const AccountSecurityContent({
    super.key,
    required this.mobile,
    this.active = true,
  });

  final bool mobile;
  final bool active;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final spacing = context.appSpacing;
    final cards = [
      _AccountProfileCard(mobile: mobile),
      _PasswordChangeCard(mobile: mobile),
      _ApiKeysCard(mobile: mobile),
    ];

    if (mobile) {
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
    return active
        ? AppPageRefreshScope(
            onRefresh: () => ref.read(accountProfileProvider.notifier).load(),
            child: content,
          )
        : content;
  }
}

class _AccountProfileCard extends ConsumerStatefulWidget {
  const _AccountProfileCard({required this.mobile});

  final bool mobile;

  @override
  ConsumerState<_AccountProfileCard> createState() =>
      _AccountProfileCardState();
}

class _AccountProfileCardState extends ConsumerState<_AccountProfileCard>
    with FormSubmitState<_AccountProfileCard> {
  final _usernameController = TextEditingController();
  bool _hasSyncedInitialUsername = false;

  @override
  bool get usesMobileFormValidation => widget.mobile;

  @override
  void dispose() {
    _usernameController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (ref.read(accountProfileProvider).isSaving || !validateForm()) return;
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

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);
    final profileState = ref.watch(accountProfileProvider);
    final account = profileState.account;
    if (!_hasSyncedInitialUsername && account != null) {
      _hasSyncedInitialUsername = true;
      _usernameController.text = account.username;
    }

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

    return _sectionCard(
      context,
      mobile: widget.mobile,
      mobileKey: const Key('mobile-account-card'),
      title: widget.mobile ? l10n.accountTitle : l10n.accountProfileTitle,
      child: AppSkeletonizer(
        enabled: showSkeleton,
        child: Column(
          crossAxisAlignment: _sectionAlignment(widget.mobile),
          children: [
            if (profileState.errorMessage != null && account == null)
              AppErrorState(
                title: l10n.errorAccountProfileLoadFailed,
                message: profileState.errorMessage!,
                variant: AppStatePanelVariant.section,
                retryKey: Key(
                  widget.mobile
                      ? 'mobile-account-retry-button'
                      : 'configuration-username-retry-button',
                ),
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
                _buildSummary(context, l10n, displayAccount),
              ],
              SizedBox(height: spacing.lg),
              Form(
                key: formKey,
                autovalidateMode: autovalidateMode ?? AutovalidateMode.disabled,
                child: Column(
                  crossAxisAlignment: _sectionAlignment(widget.mobile),
                  children: [
                    AppTextField(
                      controller: _usernameController,
                      label: l10n.accountUsername,
                      hintText: l10n.accountUsernameHint,
                      helperText: widget.mobile
                          ? l10n.accountUsernameHelpMobile
                          : null,
                      enabled: !profileState.isSaving,
                      autovalidateMode: autovalidateMode,
                      validator: (value) => (value?.trim().isEmpty ?? true)
                          ? l10n.errorUsernameRequired
                          : null,
                      textInputAction: TextInputAction.done,
                      onFieldSubmitted: (_) => _submit(),
                    ),
                    if (profileState.errorMessage != null &&
                        account != null) ...[
                      SizedBox(height: spacing.sm),
                      Text(
                        profileState.errorMessage!,
                        key: Key(
                          widget.mobile
                              ? 'mobile-account-username-error-text'
                              : 'configuration-username-error-text',
                        ),
                        style: context.appText.captionError,
                      ),
                    ],
                    SizedBox(height: spacing.lg),
                    _sectionAction(
                      widget.mobile,
                      AppButton(
                        key: Key(
                          widget.mobile
                              ? 'mobile-account-username-submit-button'
                              : 'configuration-username-submit-button',
                        ),
                        label: l10n.accountSaveUsername,
                        variant: AppButtonVariant.primary,
                        isLoading: profileState.isSaving,
                        onPressed: canSubmit ? _submit : null,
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

  Widget _buildSummary(
    BuildContext context,
    AppLocalizations l10n,
    AccountDto account,
  ) {
    final spacing = context.appSpacing;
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
}

class _PasswordChangeCard extends ConsumerStatefulWidget {
  const _PasswordChangeCard({required this.mobile});

  final bool mobile;

  @override
  ConsumerState<_PasswordChangeCard> createState() =>
      _PasswordChangeCardState();
}

class _PasswordChangeCardState extends ConsumerState<_PasswordChangeCard>
    with FormSubmitState<_PasswordChangeCard> {
  final _currentController = TextEditingController();
  final _newController = TextEditingController();
  final _confirmController = TextEditingController();

  @override
  bool get usesMobileFormValidation => widget.mobile;

  @override
  void dispose() {
    _currentController.dispose();
    _newController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (isSubmitting || !validateForm()) return;
    setSubmitting(true);
    try {
      final result = await ref
          .read(accountProfileProvider.notifier)
          .changePassword(
            currentPassword: _currentController.text.trim(),
            newPassword: _newController.text.trim(),
          );
      if (!mounted) return;
      showToast(
        result.message,
        tone: result.ok ? AppToastTone.success : AppToastTone.error,
      );
      if (result.ok) await context.logOut();
    } finally {
      if (mounted) setSubmitting(false);
    }
  }

  void _reset() {
    if (isSubmitting) return;
    formKey.currentState?.reset();
    _currentController.clear();
    _newController.clear();
    _confirmController.clear();
  }

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);

    return _sectionCard(
      context,
      mobile: widget.mobile,
      mobileKey: const Key('mobile-account-password-card'),
      title: l10n.accountChangePasswordTitle,
      child: Form(
        key: formKey,
        autovalidateMode: autovalidateMode ?? AutovalidateMode.disabled,
        child: Column(
          crossAxisAlignment: _sectionAlignment(widget.mobile),
          spacing: widget.mobile ? spacing.md : spacing.lg,
          children: [
            Text(
              l10n.accountChangePasswordNotice,
              style: context.appText.captionMuted,
            ),
            AppPasswordField(
              controller: _currentController,
              label: l10n.accountCurrentPassword,
              enabled: !isSubmitting,
              autovalidateMode: autovalidateMode,
              validator: (v) => (v?.trim().isEmpty ?? true)
                  ? l10n.accountCurrentPasswordRequired
                  : null,
              textInputAction: TextInputAction.next,
            ),
            AppPasswordField(
              controller: _newController,
              label: l10n.accountNewPassword,
              enabled: !isSubmitting,
              autovalidateMode: autovalidateMode,
              validator: (v) {
                final next = v?.trim() ?? '';
                if (next.isEmpty) return l10n.accountNewPasswordRequired;
                if (next == _currentController.text.trim()) {
                  return l10n.accountNewPasswordSameAsCurrent;
                }
                return null;
              },
              textInputAction: TextInputAction.next,
            ),
            AppPasswordField(
              controller: _confirmController,
              label: l10n.accountConfirmNewPassword,
              enabled: !isSubmitting,
              autovalidateMode: autovalidateMode,
              validator: (v) {
                final confirm = v?.trim() ?? '';
                if (confirm.isEmpty) return l10n.accountConfirmPasswordRequired;
                if (confirm != _newController.text.trim()) {
                  return l10n.accountPasswordMismatch;
                }
                return null;
              },
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _submit(),
            ),
            Padding(
              padding: EdgeInsets.only(top: widget.mobile ? spacing.xs : 0),
              child: widget.mobile
                  ? AppButton(
                      key: const Key('mobile-account-password-submit-button'),
                      label: l10n.accountConfirmChange,
                      variant: AppButtonVariant.primary,
                      isLoading: isSubmitting,
                      onPressed: isSubmitting ? null : _submit,
                    )
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      spacing: spacing.md,
                      children: [
                        AppButton(
                          key: const Key('configuration-password-reset-button'),
                          onPressed: isSubmitting ? null : _reset,
                          label: l10n.accountReset,
                        ),
                        AppButton(
                          key: const Key(
                            'configuration-password-submit-button',
                          ),
                          onPressed: isSubmitting ? null : _submit,
                          label: l10n.accountChangePasswordTitle,
                          variant: AppButtonVariant.primary,
                          isLoading: isSubmitting,
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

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
        crossAxisAlignment: _sectionAlignment(mobile),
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
              retryKey: Key(
                mobile
                    ? 'mobile-account-apikeys-retry-button'
                    : 'configuration-api-keys-retry-button',
              ),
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
              key: Key(
                mobile
                    ? 'mobile-account-apikeys-create-button'
                    : 'configuration-api-keys-create-button',
              ),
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
            key: Key(
              mobile
                  ? 'mobile-account-apikey-delete-${key.id}'
                  : 'configuration-api-key-delete-${key.id}',
            ),
            icon: const Icon(Icons.delete_outline_rounded),
            tooltip: l10n.commonDelete,
            onPressed: () => _deleteApiKey(context, ref, key),
          ),
        ],
      ),
    );
  }

  Future<void> _openGeneratePanel(BuildContext context) =>
      showAppAdaptiveModal<void>(
        context: context,
        variant: mobile
            ? AppAdaptiveModalVariant.drawer
            : AppAdaptiveModalVariant.dialog,
        drawerKey: const Key('mobile-api-key-generate-drawer'),
        desktopWidth: context.appComponentTokens.playlistDialogWidth,
        mobileMaxHeightFactor: 0.6,
        builder: (_) => const ApiKeyGeneratePanel(),
      );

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

CrossAxisAlignment _sectionAlignment(bool mobile) =>
    mobile ? CrossAxisAlignment.stretch : CrossAxisAlignment.start;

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
