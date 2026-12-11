import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/features/actors/data/actor_dto.dart';
import 'package:sakuramedia/features/actors/data/actors_api.dart';
import 'package:sakuramedia/features/actors/widgets/actor_cover_avatar_picker.dart';
import 'package:sakuramedia/features/actors/widgets/actor_profile_editor_sections.dart';
import 'package:sakuramedia/features/movies/data/movies_api.dart';
import 'package:sakuramedia/features/shared/providers/file_picker_with_bytes.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_confirm_dialog.dart';
import 'package:sakuramedia/widgets/base/forms/app_select_field.dart';
import 'package:sakuramedia/widgets/base/forms/app_text_field.dart';
import 'package:sakuramedia/widgets/base/forms/form_submit_state.dart';
import 'package:sakuramedia/widgets/base/overlays/app_adaptive_modal.dart';
import 'package:sakuramedia/widgets/base/overlays/app_bottom_form_sheet.dart';

typedef ActorProfileEditorResult = ({ActorDetailDto? actor, bool deleted});

Future<ActorProfileEditorResult?> showActorProfileEditor(
  BuildContext context, {
  required ActorDetailDto actor,
  required ActorsApi api,
  MoviesApi? moviesApi,
  Future<Uint8List> Function(String url)? fetchBytes,
}) {
  return showAppAdaptiveModal<ActorProfileEditorResult>(
    context: context,
    desktopWidth: context.appLayoutTokens.dialogWidthMd,
    builder: (_) => ActorProfileEditor(
      actor: actor,
      api: api,
      moviesApi: moviesApi,
      fetchBytes: fetchBytes,
    ),
  );
}

class ActorProfileEditor extends StatefulWidget {
  const ActorProfileEditor({
    super.key,
    required this.actor,
    required this.api,
    this.moviesApi,
    this.fetchBytes,
  });

  final ActorDetailDto actor;
  final ActorsApi api;
  final MoviesApi? moviesApi;
  final Future<Uint8List> Function(String url)? fetchBytes;

  @override
  State<ActorProfileEditor> createState() => _ActorProfileEditorState();
}

typedef _NumberFieldSpec = ({
  String apiKey,
  TextEditingController controller,
  int? Function(ActorDetailDto) readValue,
  String Function(AppLocalizations) label,
});

class _ActorProfileEditorState extends State<ActorProfileEditor>
    with FormSubmitState<ActorProfileEditor> {
  PickedFileWithBytes? _selectedImage;
  bool _clearProfileImage = false;
  late final TextEditingController _nameController;
  late final TextEditingController _aliasInputController;
  late final TextEditingController _displayNameController;
  late final TextEditingController _birthdayController;
  late final TextEditingController _cupController;
  late final TextEditingController _birthplaceController;
  late final TextEditingController _bloodTypeController;
  late final List<_NumberFieldSpec> _numberFields;

  late ActorDetailDto _currentActor;
  late List<String> _aliases;
  int _gender = 0;
  String? _errorMessage;

  @override
  bool get usesMobileFormValidation =>
      AppAdaptiveModalShellScope.maybeIsDrawer(context);

  @override
  void initState() {
    super.initState();
    final actor = widget.actor;
    _currentActor = actor;
    _gender = actor.gender;
    _nameController = TextEditingController(text: actor.summary.name);
    _aliasInputController = TextEditingController();
    _aliases = List<String>.of(actor.summary.secondaryAliases);
    _displayNameController = TextEditingController(
      text: actor.displayNameOverride ?? '',
    );
    _birthdayController = TextEditingController(
      text: _formatDate(actor.birthday),
    );
    _cupController = TextEditingController(text: actor.cup ?? '');
    _birthplaceController = TextEditingController(text: actor.birthplace ?? '');
    _bloodTypeController = TextEditingController(text: actor.bloodType ?? '');
    _numberFields = <_NumberFieldSpec>[
      (
        apiKey: 'height_cm',
        controller: TextEditingController(
          text: actor.heightCm?.toString() ?? '',
        ),
        readValue: (a) => a.heightCm,
        label: (l10n) => l10n.actorProfileHeightLabel,
      ),
      (
        apiKey: 'bust_cm',
        controller: TextEditingController(text: actor.bustCm?.toString() ?? ''),
        readValue: (a) => a.bustCm,
        label: (l10n) => l10n.actorProfileBustLabel,
      ),
      (
        apiKey: 'waist_cm',
        controller: TextEditingController(
          text: actor.waistCm?.toString() ?? '',
        ),
        readValue: (a) => a.waistCm,
        label: (l10n) => l10n.actorProfileWaistLabel,
      ),
      (
        apiKey: 'hips_cm',
        controller: TextEditingController(text: actor.hipsCm?.toString() ?? ''),
        readValue: (a) => a.hipsCm,
        label: (l10n) => l10n.actorProfileHipsLabel,
      ),
    ];
  }

  @override
  void dispose() {
    _nameController.dispose();
    _aliasInputController.dispose();
    _displayNameController.dispose();
    _birthdayController.dispose();
    _cupController.dispose();
    _birthplaceController.dispose();
    _bloodTypeController.dispose();
    for (final field in _numberFields) {
      field.controller.dispose();
    }
    super.dispose();
  }

  void _addAliasesFromInput() {
    final raw = _aliasInputController.text;
    if (raw.trim().isEmpty) return;
    final parts = raw
        .split(RegExp(r'[,，/、\n]+'))
        .map((item) => item.trim())
        .where((item) => item.isNotEmpty);
    final primaryKey = _nameController.text.trim().toLowerCase();
    final existing = <String>{
      if (primaryKey.isNotEmpty) primaryKey,
      ..._aliases.map((item) => item.toLowerCase()),
    };
    final added = <String>[];
    for (final part in parts) {
      final key = part.toLowerCase();
      if (existing.add(key)) {
        added.add(part);
      }
    }
    _aliasInputController.clear();
    if (added.isNotEmpty) {
      setState(() => _aliases = <String>[..._aliases, ...added]);
    }
  }

  void _promoteAliasToPrimary(String alias) {
    final nextPrimary = alias.trim();
    if (nextPrimary.isEmpty) return;
    final previousPrimary = _nameController.text.trim();
    final nextKey = nextPrimary.toLowerCase();
    final nextAliases = _aliases
        .where((item) => item.trim().toLowerCase() != nextKey)
        .toList();
    if (previousPrimary.isNotEmpty &&
        previousPrimary.toLowerCase() != nextKey &&
        !nextAliases.any(
          (item) => item.trim().toLowerCase() == previousPrimary.toLowerCase(),
        )) {
      nextAliases.insert(0, previousPrimary);
    }
    setState(() {
      _nameController.text = nextPrimary;
      _aliases = nextAliases;
    });
  }

  void _removeAlias(String alias) {
    setState(() {
      _aliases = _aliases.where((item) => item != alias).toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    final title = AppLocalizations.of(context).actorProfileEditorTitle;
    final body = _buildBody(context);
    if (AppAdaptiveModalShellScope.maybeIsDrawer(context)) {
      return AppBottomFormSheet(
        formKey: formKey,
        title: title,
        body: body,
        isSubmitting: isSubmitting,
        onSubmit: _submit,
      );
    }
    return AppBottomFormSheet.desktop(
      formKey: formKey,
      title: title,
      body: body,
      isSubmitting: isSubmitting,
      onSubmit: _submit,
    );
  }

  Widget _buildBody(BuildContext context) {
    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_errorMessage != null) ...[
          Text(_errorMessage!, style: context.appText.captionError),
          SizedBox(height: spacing.md),
        ],
        ActorProfileAvatarSection(
          actor: _currentActor,
          selectedImage: _selectedImage,
          clearProfileImage: _clearProfileImage,
          canCropFromCover:
              widget.moviesApi != null && widget.fetchBytes != null,
          isSubmitting: isSubmitting,
          onToggleResetAvatar: _toggleResetAvatar,
          onPickFromMovieCover: _pickFromMovieCover,
          onPickImage: _pickImage,
        ),
        SizedBox(height: spacing.xl),
        Text(
          l10n.actorProfileIdentitySectionTitle,
          style: context.appText.bodyMid,
        ),
        SizedBox(height: spacing.md),
        AppTextField(
          controller: _nameController,
          label: l10n.actorProfilePrimaryNameLabel,
          hintText: l10n.actorProfilePrimaryNameHint,
          enabled: !isSubmitting,
          autovalidateMode: autovalidateMode,
          maxLines: 1,
          validator: (value) {
            final trimmed = value?.trim() ?? '';
            if (trimmed.isEmpty) return l10n.actorProfilePrimaryNameRequired;
            if (trimmed.length > 255) {
              return l10n.actorProfilePrimaryNameTooLong;
            }
            return null;
          },
        ),
        SizedBox(height: spacing.md),
        ActorProfileAliasEditorSection(
          aliases: _aliases,
          inputController: _aliasInputController,
          isSubmitting: isSubmitting,
          onAddFromInput: _addAliasesFromInput,
          onPromoteAlias: _promoteAliasToPrimary,
          onRemoveAlias: _removeAlias,
        ),
        SizedBox(height: spacing.md),
        AppTextField(
          controller: _displayNameController,
          label: l10n.actorProfileDisplayNameLabel,
          hintText: l10n.actorProfileDisplayNameHint,
          enabled: !isSubmitting,
          autovalidateMode: autovalidateMode,
          maxLines: 1,
          validator: (value) => (value?.trim().length ?? 0) > 255
              ? l10n.actorProfileAliasTooLong
              : null,
        ),
        SizedBox(height: spacing.xl),
        Text(
          l10n.actorProfileBasicSectionTitle,
          style: context.appText.bodyMid,
        ),
        SizedBox(height: spacing.md),
        AppSelectField<int>(
          label: l10n.actorProfileGenderLabel,
          value: _gender,
          items: [
            DropdownMenuItem(value: 0, child: Text(l10n.commonUnknown)),
            DropdownMenuItem(
              value: 1,
              child: Text(l10n.actorGenderFemaleOption),
            ),
            DropdownMenuItem(value: 2, child: Text(l10n.actorGenderMaleOption)),
          ],
          onChanged: isSubmitting
              ? null
              : (value) => setState(() => _gender = value ?? 0),
        ),
        SizedBox(height: spacing.md),
        AppTextField(
          controller: _birthdayController,
          label: l10n.actorBirthdayLabel,
          hintText: 'YYYY-MM-DD',
          enabled: !isSubmitting,
          autovalidateMode: autovalidateMode,
          keyboardType: TextInputType.datetime,
          validator: (value) => _validateBirthday(value, l10n),
        ),
        for (final field in _numberFields) ...[
          SizedBox(height: spacing.md),
          AppTextField(
            controller: field.controller,
            label: field.label(l10n),
            enabled: !isSubmitting,
            autovalidateMode: autovalidateMode,
            keyboardType: TextInputType.number,
            validator: (value) => _validatePositiveNumber(value, l10n),
          ),
        ],
        SizedBox(height: spacing.md),
        AppTextField(
          controller: _cupController,
          label: l10n.actorCupLabel,
          hintText: l10n.actorProfileCupHint,
          enabled: !isSubmitting,
          autovalidateMode: autovalidateMode,
          textInputAction: TextInputAction.next,
          validator: (value) => _validateCup(value, l10n),
        ),
        SizedBox(height: spacing.md),
        AppTextField(
          controller: _birthplaceController,
          label: l10n.actorBirthplaceLabel,
          enabled: !isSubmitting,
          autovalidateMode: autovalidateMode,
          validator: (value) => (value?.trim().length ?? 0) > 255
              ? l10n.actorProfileTextTooLong
              : null,
        ),
        SizedBox(height: spacing.md),
        AppTextField(
          controller: _bloodTypeController,
          label: l10n.actorBloodTypeLabel,
          hintText: l10n.actorProfileBloodTypeHint,
          enabled: !isSubmitting,
          autovalidateMode: autovalidateMode,
          validator: (value) => _validateBloodType(value, l10n),
        ),
        SizedBox(height: spacing.xl),
        ActorProfileDangerSection(
          movieCount: _currentActor.summary.movieCount,
          isSubmitting: isSubmitting,
          onDelete: _confirmDelete,
        ),
      ],
    );
  }

  void _toggleResetAvatar() {
    setState(() {
      if (_selectedImage != null) {
        _selectedImage = null;
        _clearProfileImage = false;
      } else {
        _clearProfileImage = !_clearProfileImage;
      }
      _errorMessage = null;
    });
  }

  Future<void> _pickFromMovieCover() async {
    final moviesApi = widget.moviesApi;
    final fetchBytes = widget.fetchBytes;
    if (moviesApi == null || fetchBytes == null) return;
    final picked = await showActorCoverAvatarPicker(
      context,
      actorId: _currentActor.summary.id,
      moviesApi: moviesApi,
      fetchBytes: fetchBytes,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _selectedImage = picked;
      _clearProfileImage = false;
      _errorMessage = null;
    });
  }

  Future<void> _pickImage() async {
    final l10n = AppLocalizations.of(context);
    try {
      final picked = await pickFileWithBytes(
        allowedExtensions: const <String>['jpg', 'jpeg', 'png', 'webp'],
        unreadableMessage: l10n.actorProfileImageUnreadable,
        pickerUnavailableMessage: l10n.actorProfileImagePickerUnavailable,
        openFailureMessage: l10n.actorProfileImageOpenFailed,
        l10n: l10n,
      );
      if (picked == null || !mounted) return;
      setState(() {
        _selectedImage = picked;
        _clearProfileImage = false;
        _errorMessage = null;
      });
    } on FilePickerWithBytesException catch (error) {
      if (mounted) {
        setState(() => _errorMessage = error.message);
      }
    }
  }

  Future<void> _confirmDelete() async {
    if (isSubmitting) return;
    final l10n = AppLocalizations.of(context);
    final confirmed = await showAppConfirmDialog(
      context,
      title: l10n.actorDeleteConfirmTitle,
      message: l10n.actorDeleteConfirmMessage(
        _currentActor.summary.displayName,
      ),
      confirmLabel: l10n.commonDelete,
      danger: true,
      failureFallback: l10n.actorDeleteFailed,
      onConfirm: () =>
          widget.api.deleteActor(actorId: _currentActor.summary.id),
    );
    if (!confirmed || !mounted) return;
    Navigator.of(context).pop((actor: null, deleted: true));
  }

  Future<void> _submit() async {
    _addAliasesFromInput();
    if (isSubmitting || !validateForm()) return;

    final changes = _collectChanges();
    if (changes.isEmpty && _selectedImage == null && !_clearProfileImage) {
      Navigator.of(context).pop((actor: _currentActor, deleted: false));
      return;
    }

    setSubmitting(true);
    setState(() => _errorMessage = null);

    try {
      var current = _currentActor;
      if (changes.isNotEmpty) {
        current = await widget.api.updateActor(
          actorId: current.summary.id,
          expectedRevision: current.mutationRevision,
          changes: changes,
        );
      }
      if (_selectedImage != null) {
        current = await widget.api.uploadActorProfileImage(
          actorId: current.summary.id,
          expectedRevision: current.mutationRevision,
          bytes: _selectedImage!.bytes,
          fileName: _selectedImage!.fileName,
        );
      } else if (_clearProfileImage && current.hasProfileImageOverride) {
        current = await widget.api.clearActorProfileImage(
          actorId: current.summary.id,
          expectedRevision: current.mutationRevision,
        );
      }
      _currentActor = current;
      if (mounted) {
        Navigator.of(context).pop((actor: current, deleted: false));
      }
    } catch (error) {
      if (mounted) {
        final l10n = AppLocalizations.of(context);
        setSubmitting(false);
        setState(() {
          _errorMessage = apiErrorMessage(
            error,
            fallback: l10n.actorProfileSaveFailed,
            l10n: l10n,
          );
        });
      }
    }
  }

  Map<String, dynamic> _collectChanges() {
    final changes = <String, dynamic>{};
    final nextName = _nameController.text.trim();
    if (nextName != _currentActor.summary.name) {
      changes['name'] = nextName;
    }
    if (changes.containsKey('name') ||
        !listEquals(_aliases, _currentActor.summary.secondaryAliases)) {
      changes['alias_name'] = _aliases.isEmpty ? null : _aliases.join(' / ');
    }
    final displayName = _nullableText(_displayNameController.text);
    if (displayName != _currentActor.displayNameOverride) {
      changes['display_name_override'] = displayName;
    }
    if (_gender != _currentActor.gender) {
      changes['gender'] = _gender;
    }
    final birthday = _nullableText(_birthdayController.text);
    final currentBirthday = _currentActor.birthday == null
        ? null
        : _formatDate(_currentActor.birthday);
    if (birthday != currentBirthday) {
      changes['birthday'] = birthday;
    }
    for (final field in _numberFields) {
      final value = _nullableText(field.controller.text);
      final parsed = value == null ? null : int.parse(value);
      if (parsed != field.readValue(_currentActor)) {
        changes[field.apiKey] = parsed;
      }
    }

    final cup = _nullableText(_cupController.text)?.toUpperCase();
    if (cup != _currentActor.cup) {
      changes['cup'] = cup;
    }
    final birthplace = _nullableText(_birthplaceController.text);
    if (birthplace != _currentActor.birthplace) {
      changes['birthplace'] = birthplace;
    }
    final bloodType = _nullableText(_bloodTypeController.text)?.toUpperCase();
    final currentBloodType = _currentActor.bloodType?.toUpperCase();
    if (bloodType != currentBloodType) {
      changes['blood_type'] = bloodType;
    }
    return changes;
  }

  String? _validateBirthday(String? value, AppLocalizations l10n) {
    final normalized = value?.trim() ?? '';
    if (normalized.isEmpty) return null;
    final date = DateTime.tryParse(normalized);
    if (date == null || normalized != _formatDate(date)) {
      return l10n.actorProfileBirthdayFormatInvalid;
    }
    if (date.isAfter(DateTime.now())) {
      return l10n.actorProfileBirthdayInFuture;
    }
    return null;
  }

  String? _validatePositiveNumber(String? value, AppLocalizations l10n) {
    final normalized = value?.trim() ?? '';
    if (normalized.isEmpty) return null;
    final parsed = int.tryParse(normalized);
    return parsed == null || parsed <= 0
        ? l10n.actorProfilePositiveIntegerRequired
        : null;
  }

  String? _validateCup(String? value, AppLocalizations l10n) {
    final normalized = value?.trim() ?? '';
    if (normalized.isEmpty) return null;
    return RegExp(r'^[A-Z]$').hasMatch(normalized)
        ? null
        : l10n.actorProfileCupFormatInvalid;
  }

  String? _validateBloodType(String? value, AppLocalizations l10n) {
    final normalized = value?.trim().toUpperCase() ?? '';
    if (normalized.isEmpty) return null;
    return const {'A', 'B', 'O', 'AB'}.contains(normalized)
        ? null
        : l10n.actorProfileBloodTypeFormatInvalid;
  }

  static String? _nullableText(String value) {
    final normalized = value.trim();
    return normalized.isEmpty ? null : normalized;
  }

  static String _formatDate(DateTime? value) {
    if (value == null) return '';
    final month = value.month.toString().padLeft(2, '0');
    final day = value.day.toString().padLeft(2, '0');
    return '${value.year}-$month-$day';
  }
}
