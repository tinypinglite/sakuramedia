import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/forms/app_text_field.dart';
import 'package:sakuramedia/widgets/base/overlays/app_adaptive_modal.dart';
import 'package:sakuramedia/widgets/base/overlays/app_bottom_form_sheet.dart';
import 'package:sakuramedia/widgets/base/overlays/app_modal_dismiss_controller.dart';

const double _drawerMaxHeightFactor = 0.62;

class CollectionEditorCopy {
  const CollectionEditorCopy({
    required this.title,
    required this.nameHint,
    required this.descriptionHint,
    required this.nameRequiredMessage,
    required this.submitLabel,
    required this.errorFallback,
  });

  final String title;
  final String nameHint;
  final String descriptionHint;
  final String nameRequiredMessage;
  final String submitLabel;
  final String errorFallback;
}

class CollectionEditorConfig<T> {
  const CollectionEditorConfig({
    required this.copy,
    required this.onSubmit,
    this.initialName = '',
    this.initialDescription = '',
  });

  final CollectionEditorCopy copy;
  final Future<T> Function(WidgetRef ref, String name, String description)
  onSubmit;
  final String initialName;
  final String initialDescription;
}

Future<T?> showCollectionEditor<T>(
  BuildContext context, {
  required CollectionEditorConfig<T> config,
}) async {
  final dismissController = AppModalDismissController();
  try {
    return await showAppAdaptiveModal<T>(
      context: context,
      desktopWidth: context.appComponentTokens.playlistDialogWidth,
      mobileMaxHeightFactor: _drawerMaxHeightFactor,
      dismissController: dismissController,
      builder: (modalContext) => CollectionEditorDialog<T>(
        config: config,
        dismissController: dismissController,
      ),
    );
  } finally {
    dismissController.dispose();
  }
}

class CollectionEditorDialog<T> extends ConsumerStatefulWidget {
  const CollectionEditorDialog({
    super.key,
    required this.config,
    this.dismissController,
  });

  final CollectionEditorConfig<T> config;
  final AppModalDismissController? dismissController;

  @override
  ConsumerState<CollectionEditorDialog<T>> createState() =>
      _CollectionEditorDialogState<T>();
}

class _CollectionEditorDialogState<T>
    extends ConsumerState<CollectionEditorDialog<T>> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _descriptionController;
  bool _isSubmitting = false;
  bool _hasAttemptedSubmit = false;

  CollectionEditorConfig<T> get _config => widget.config;

  AutovalidateMode get _autovalidateMode => _hasAttemptedSubmit
      ? AutovalidateMode.onUserInteraction
      : AutovalidateMode.disabled;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: _config.initialName);
    _descriptionController = TextEditingController(
      text: _config.initialDescription,
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDrawer = AppAdaptiveModalShellScope.maybeIsDrawer(context);
    if (isDrawer) {
      return AppBottomFormSheet(
        formKey: _formKey,
        title: _config.copy.title,
        submitLabel: _config.copy.submitLabel,
        isSubmitting: _isSubmitting,
        dismissController: widget.dismissController,
        onSubmit: _submit,
        body: _buildFields(context),
      );
    }
    return AppBottomFormSheet.desktop(
      formKey: _formKey,
      title: _config.copy.title,
      submitLabel: _config.copy.submitLabel,
      isSubmitting: _isSubmitting,
      dismissController: widget.dismissController,
      onSubmit: _submit,
      body: _buildFields(context),
    );
  }

  Widget _buildFields(BuildContext context) {
    final spacing = context.appSpacing;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppTextField(
          controller: _nameController,
          hintText: _config.copy.nameHint,
          enabled: !_isSubmitting,
          autovalidateMode: _autovalidateMode,
          validator: (value) => value == null || value.trim().isEmpty
              ? _config.copy.nameRequiredMessage
              : null,
        ),
        SizedBox(height: spacing.sm),
        AppTextField(
          controller: _descriptionController,
          hintText: _config.copy.descriptionHint,
          enabled: !_isSubmitting,
          autovalidateMode: _autovalidateMode,
          minLines: 1,
          maxLines: 3,
        ),
      ],
    );
  }

  Future<void> _submit() async {
    if (_isSubmitting) {
      return;
    }
    FocusScope.of(context).unfocus();
    if (!_hasAttemptedSubmit) {
      setState(() => _hasAttemptedSubmit = true);
    }
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    widget.dismissController?.setLocked(true);
    setState(() => _isSubmitting = true);
    try {
      final result = await _config.onSubmit(
        ref,
        _nameController.text,
        _descriptionController.text,
      );
      if (!mounted) {
        return;
      }
      widget.dismissController?.setLocked(false);
      Navigator.of(context).pop(result);
    } catch (error) {
      if (!mounted) {
        return;
      }
      final l10n = AppLocalizations.of(context);
      showToast(
        apiErrorMessage(
          error,
          fallback: _config.copy.errorFallback,
          l10n: l10n,
        ),
        tone: AppToastTone.error,
      );
      widget.dismissController?.setLocked(false);
      setState(() => _isSubmitting = false);
    }
  }
}
