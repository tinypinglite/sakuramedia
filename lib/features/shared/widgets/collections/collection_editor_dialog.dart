import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/forms/app_text_field.dart';
import 'package:sakuramedia/widgets/base/overlays/app_adaptive_modal.dart';
import 'package:sakuramedia/widgets/base/overlays/app_bottom_drawer.dart';
import 'package:sakuramedia/widgets/base/overlays/app_bottom_drawer_scroll_region.dart';
import 'package:sakuramedia/widgets/base/overlays/app_bottom_form_sheet.dart';
import 'package:sakuramedia/widgets/base/overlays/app_dialog.dart';
import 'package:sakuramedia/widgets/base/overlays/app_modal_action_row.dart';
import 'package:sakuramedia/widgets/base/overlays/app_modal_dismiss_controller.dart';

enum CollectionEditorPresentation { dialog, drawer, bottomFormSheet, adaptive }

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
    required this.presentation,
    required this.copy,
    required this.onSubmit,
    this.initialName = '',
    this.initialDescription = '',
  });

  final CollectionEditorPresentation presentation;
  final CollectionEditorCopy copy;
  final Future<T> Function(WidgetRef ref, String name, String description)
  onSubmit;
  final String initialName;
  final String initialDescription;
}

Future<T?> showCollectionEditor<T>(
  BuildContext context, {
  required CollectionEditorConfig<T> config,
}) {
  Widget scrollInDrawer(Widget child) => AppBottomDrawerScrollRegion(
    builder: (_, controller) =>
        SingleChildScrollView(controller: controller, child: child),
  );

  return switch (config.presentation) {
    CollectionEditorPresentation.dialog => showAppDialog<T>(
      context: context,
      builder: (_) => CollectionEditorDialog<T>(config: config),
    ),
    CollectionEditorPresentation.drawer => showAppBottomDrawer<T>(
      context: context,
      maxHeightFactor: _drawerMaxHeightFactor,
      builder: (_) => scrollInDrawer(CollectionEditorDialog<T>(config: config)),
    ),
    CollectionEditorPresentation.bottomFormSheet => showAppBottomDrawer<T>(
      context: context,
      maxHeightFactor: _drawerMaxHeightFactor,
      builder: (_) => CollectionEditorDialog<T>(config: config),
    ),
    CollectionEditorPresentation.adaptive => showAppAdaptiveModal<T>(
      context: context,
      mobileMaxHeightFactor: _drawerMaxHeightFactor,
      builder: (modalContext) {
        final child = CollectionEditorDialog<T>(config: config);
        return AppAdaptiveModalShellScope.maybeIsDrawer(modalContext)
            ? scrollInDrawer(child)
            : SingleChildScrollView(child: child);
      },
    ),
  };
}

class CollectionEditorDialog<T> extends ConsumerStatefulWidget {
  const CollectionEditorDialog({super.key, required this.config});

  final CollectionEditorConfig<T> config;

  @override
  ConsumerState<CollectionEditorDialog<T>> createState() =>
      _CollectionEditorDialogState<T>();
}

class _CollectionEditorDialogState<T>
    extends ConsumerState<CollectionEditorDialog<T>> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _descriptionController;
  final AppModalDismissController _dismissController =
      AppModalDismissController();
  bool _isSubmitting = false;
  bool _hasAttemptedSubmit = false;

  CollectionEditorConfig<T> get _config => widget.config;

  bool get _isDrawer {
    if (_config.presentation == CollectionEditorPresentation.drawer ||
        _config.presentation == CollectionEditorPresentation.bottomFormSheet) {
      return true;
    }
    if (_config.presentation == CollectionEditorPresentation.adaptive) {
      return AppAdaptiveModalShellScope.maybeIsDrawer(context);
    }
    return false;
  }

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
    _dismissController.dispose();
    _nameController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    switch (_config.presentation) {
      case CollectionEditorPresentation.dialog:
        return AppDesktopDialog(
          width: context.appComponentTokens.playlistDialogWidth,
          child: _buildForm(context),
        );
      case CollectionEditorPresentation.bottomFormSheet:
        return AppBottomFormSheet(
          formKey: _formKey,
          title: _config.copy.title,
          submitLabel: _config.copy.submitLabel,
          isSubmitting: _isSubmitting,
          onSubmit: _submit,
          body: _buildFields(context),
        );
      case CollectionEditorPresentation.drawer:
      case CollectionEditorPresentation.adaptive:
        return _buildForm(context);
    }
  }

  Widget _buildForm(BuildContext context) {
    final spacing = context.appSpacing;
    return AppModalDismissScope(
      controller: _dismissController,
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_config.copy.title, style: context.appText.subtitle),
            SizedBox(height: spacing.md),
            _buildFields(context),
            SizedBox(height: spacing.md),
            AppModalActionRow(
              submitLabel: _config.copy.submitLabel,
              isSubmitting: _isSubmitting,
              showCancel: false,
              equalWidth: _isDrawer,
              onSubmit: _submit,
            ),
          ],
        ),
      ),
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

    _dismissController.setLocked(true);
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
      _dismissController.setLocked(false);
      setState(() => _isSubmitting = false);
    }
  }
}
