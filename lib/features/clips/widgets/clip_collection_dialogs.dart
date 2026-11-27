import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/features/clips/data/clip_collection_dto.dart';
import 'package:sakuramedia/features/clips/providers/clip_collections_overview_provider.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/widgets/base/overlays/app_adaptive_modal.dart';
import 'package:sakuramedia/features/shared/widgets/collections/collection_editor_dialog.dart';
import 'package:sakuramedia/features/shared/widgets/collections/collection_membership_dialog.dart';
import 'package:sakuramedia/features/shared/widgets/collections/collection_target_picker.dart';

/// 新建切片合集，成功返回新建的合集。
Future<ClipCollectionDto?> showCreateClipCollectionDialog(
  BuildContext context, {
  CollectionEditorPresentation presentation =
      CollectionEditorPresentation.dialog,
}) {
  return _showClipCollectionEditDialog(context, presentation: presentation);
}

/// 编辑已有合集（名称 / 描述），成功返回更新后的合集。
Future<ClipCollectionDto?> showEditClipCollectionDialog(
  BuildContext context, {
  required ClipCollectionDto collection,
  CollectionEditorPresentation presentation =
      CollectionEditorPresentation.dialog,
}) {
  return _showClipCollectionEditDialog(
    context,
    collection: collection,
    presentation: presentation,
  );
}

Future<ClipCollectionDto?> _showClipCollectionEditDialog(
  BuildContext context, {
  ClipCollectionDto? collection,
  required CollectionEditorPresentation presentation,
}) {
  final l10n = AppLocalizations.of(context);
  final isEditing = collection != null;
  return showCollectionEditor<ClipCollectionDto>(
    context,
    config: CollectionEditorConfig<ClipCollectionDto>(
      presentation: presentation,
      keyPrefix: 'clip-collection',
      copy: CollectionEditorCopy(
        title: isEditing ? l10n.clipCollectionEdit : l10n.clipCollectionCreate,
        nameHint: l10n.clipCollectionNameHint,
        descriptionHint: l10n.clipCollectionDescriptionHint,
        nameRequiredMessage: l10n.clipCollectionNameRequired,
        submitLabel: isEditing
            ? l10n.commonSave
            : l10n.clipCollectionCreateAction,
      ),
      initialName: collection?.name ?? '',
      initialDescription: collection?.description ?? '',
      errorFallback: (l10n) => isEditing
          ? l10n.clipCollectionSaveFailed
          : l10n.clipCollectionCreateFailed,
      drawerKey: const Key('clip-collection-edit-bottom-sheet'),
      drawerMaxHeightFactor: 0.62,
      onSubmit: (ref, name, description) {
        final api = ref.read(clipCollectionsApiProvider);
        if (collection == null) {
          return api.createCollection(name: name, description: description);
        }
        return api.updateCollection(
          collectionId: collection.id,
          payload: UpdateClipCollectionPayload(
            name: name.trim(),
            description: description.trim(),
          ),
        );
      },
    ),
  );
}

/// 弹出「加入合集」选择器，勾选切换切片与合集的归属（即时生效）。
Future<void> showAddToClipCollectionDialog(
  BuildContext context, {
  required int clipId,
  AppAdaptiveModalVariant presentation = AppAdaptiveModalVariant.dialog,
}) {
  final l10n = AppLocalizations.of(context);
  return showCollectionMembershipDialog<ClipCollectionDto>(
    context: context,
    variant: presentation,
    config: CollectionMembershipConfig<ClipCollectionDto>(
      keyPrefix: 'add-to-clip-collection',
      searchHint: l10n.clipCollectionSearchHint,
      createLabel: l10n.clipCollectionCreate,
      emptyMessage: l10n.clipCollectionEmptyCreateHint,
      noMatchMessage: l10n.clipCollectionNoMatch,
      loadErrorFallback: l10n.clipCollectionCollectionsLoadFailed,
      addErrorFallback: l10n.clipCollectionAddFailed,
      removeErrorFallback: l10n.clipCollectionRemoveFailed,
      loadCollections: (ref) =>
          ref.read(clipCollectionsOverviewProvider.future),
      loadSelectedIds: (ref) async {
        final detail = await ref
            .read(clipsApiProvider)
            .getClipDetail(clipId: clipId);
        return detail.collections.map((collection) => collection.id).toSet();
      },
      add: (ref, collectionId) => ref
          .read(clipCollectionsApiProvider)
          .addClipToCollection(collectionId: collectionId, clipId: clipId),
      remove: (ref, collectionId) => ref
          .read(clipCollectionsApiProvider)
          .removeClipFromCollection(collectionId: collectionId, clipId: clipId),
      createCollection: (context, ref) => showCreateClipCollectionDialog(
        context,
        presentation: _editorPresentation(
          AppAdaptiveModalShellScope.maybeIsDrawer(context),
        ),
      ),
      idOf: (collection) => collection.id,
      nameOf: (collection) => collection.name,
      countOf: (collection) => collection.clipCount,
      dialogKey: const Key('add-to-clip-collection-dialog'),
      drawerKey: const Key('add-to-clip-collection-bottom-sheet'),
    ),
  );
}

/// 选择一个目标切片合集（批量加入合集用）。返回选中的合集；取消返回 `null`。
///
/// 与单条即时加入的 [showAddToClipCollectionDialog] 不同：本弹窗只负责「选中并返回」，
/// 实际加入动作由调用方批量执行。
Future<ClipCollectionDto?> showPickClipCollectionDialog(
  BuildContext context, {
  AppAdaptiveModalVariant presentation = AppAdaptiveModalVariant.dialog,
  int? excludedCollectionId,
}) {
  final l10n = AppLocalizations.of(context);
  return showCollectionTargetPicker<ClipCollectionDto>(
    context: context,
    variant: presentation,
    drawerKey: const Key('pick-clip-collection-bottom-sheet'),
    optionKeyPrefix: 'pick-clip-collection-',
    watchCollections: (ref) => ref.watch(clipCollectionsOverviewProvider),
    idOf: (collection) => collection.id,
    nameOf: (collection) => collection.name,
    countTextOf: (collection) =>
        l10n.clipCollectionClipCount(collection.clipCount),
    excludedCollectionId: excludedCollectionId,
    onCreate: (context, isDrawer) => showCreateClipCollectionDialog(
      context,
      presentation: _editorPresentation(isDrawer),
    ),
  );
}

CollectionEditorPresentation _editorPresentation(bool isDrawer) => isDrawer
    ? CollectionEditorPresentation.drawer
    : CollectionEditorPresentation.dialog;
