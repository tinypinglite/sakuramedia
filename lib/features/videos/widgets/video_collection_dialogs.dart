import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/features/videos/data/video_dto.dart';
import 'package:sakuramedia/features/videos/providers/video_collections_overview_provider.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/widgets/base/forms/app_picker_layout.dart';
import 'package:sakuramedia/widgets/base/overlays/app_adaptive_modal.dart';
import 'package:sakuramedia/features/shared/widgets/collections/collection_editor_dialog.dart';
import 'package:sakuramedia/features/shared/widgets/collections/collection_membership_dialog.dart';
import 'package:sakuramedia/features/shared/widgets/collections/collection_picker_results.dart';
import 'package:sakuramedia/features/shared/widgets/collections/collection_target_picker.dart';

CollectionEditorPresentation _editorPresentation(bool isDrawer) => isDrawer
    ? CollectionEditorPresentation.bottomFormSheet
    : CollectionEditorPresentation.dialog;

/// 打开视频合集创建/编辑对话框。[existing] 为空表示创建。返回最新 [VideoCollectionDto]。
Future<VideoCollectionDto?> showVideoCollectionDialog(
  BuildContext context, {
  VideoCollectionDto? existing,
  CollectionEditorPresentation presentation =
      CollectionEditorPresentation.dialog,
}) {
  final l10n = AppLocalizations.of(context);
  final isEditing = existing != null;
  return showCollectionEditor<VideoCollectionDto>(
    context,
    config: CollectionEditorConfig<VideoCollectionDto>(
      presentation: presentation,
      keyPrefix: 'video-collection',
      copy: CollectionEditorCopy(
        title: isEditing ? l10n.videoEditCollection : l10n.videoNewCollection,
        nameHint: l10n.videoCollectionNameHint,
        descriptionHint: l10n.videoCollectionDescriptionHint,
        nameRequiredMessage: l10n.videoCollectionNameRequired,
        submitLabel: isEditing ? l10n.commonSave : l10n.videoCreateCollection,
      ),
      initialName: existing?.name ?? '',
      initialDescription: existing?.description ?? '',
      headerStyle: CollectionEditorHeaderStyle.strong,
      dialogWidth: 420,
      drawerKey: const Key('video-collection-edit-bottom-sheet'),
      drawerMaxHeightFactor: 0.62,
      errorFallback: (l10n) =>
          isEditing ? l10n.videoSaveFailed : l10n.videoCreateFailed,
      onSubmit: (ref, name, description) {
        final api = ref.read(videoCollectionsApiProvider);
        if (existing == null) {
          return api.createCollection(name: name, description: description);
        }
        return api.updateCollection(
          collectionId: existing.id,
          payload: VideoCollectionUpdatePayload(
            name: name.trim(),
            description: description.trim(),
          ),
        );
      },
    ),
  );
}

/// 弹出「加入合集」选择器，勾选切换视频与合集的归属（即时生效）。
Future<void> showAddToVideoCollectionDialog(
  BuildContext context, {
  required int videoItemId,
  List<VideoCollectionRef> collectedRefs = const <VideoCollectionRef>[],
  AppAdaptiveModalVariant presentation = AppAdaptiveModalVariant.dialog,
}) {
  final l10n = AppLocalizations.of(context);
  return showCollectionMembershipDialog<VideoCollectionDto>(
    context: context,
    variant: presentation,
    config: CollectionMembershipConfig<VideoCollectionDto>(
      keyPrefix: 'add-to-video-collection',
      searchHint: l10n.videoSearchCollections,
      createLabel: l10n.videoCreateCollectionAndAdd,
      emptyMessage: l10n.videoCollectionsEmptyDialog,
      noMatchMessage: l10n.videoCollectionsNoMatch,
      loadErrorFallback: l10n.videoCollectionsLoadFailedShort,
      addErrorFallback: l10n.videoAddToCollectionFailedShort,
      removeErrorFallback: l10n.videoRemoveFromCollectionFailed,
      loadCollections: (ref) =>
          ref.read(videoCollectionsOverviewProvider.future),
      loadSelectedIds: (ref) async =>
          collectedRefs.map((collection) => collection.id).toSet(),
      add: (ref, collectionId) => ref
          .read(videoCollectionsApiProvider)
          .addVideoToCollection(
            collectionId: collectionId,
            videoItemId: videoItemId,
          ),
      remove: (ref, collectionId) => ref
          .read(videoCollectionsApiProvider)
          .removeVideoFromCollection(
            collectionId: collectionId,
            videoItemId: videoItemId,
          ),
      createCollection: (context, ref) => showVideoCollectionDialog(
        context,
        presentation: _editorPresentation(
          AppAdaptiveModalShellScope.maybeIsDrawer(context),
        ),
      ),
      idOf: (collection) => collection.id,
      nameOf: (collection) => collection.name,
      countOf: (collection) => collection.itemCount,
      dialogKey: const Key('add-to-video-collection-dialog'),
      drawerKey: const Key('add-to-video-collection-bottom-sheet'),
    ),
  );
}

/// 选择一个目标视频合集（批量加入合集用）。返回选中的合集；取消返回 `null`。
Future<VideoCollectionDto?> showPickVideoCollectionDialog(
  BuildContext context, {
  AppAdaptiveModalVariant presentation = AppAdaptiveModalVariant.dialog,
  int? excludedCollectionId,
}) {
  final l10n = AppLocalizations.of(context);
  return showCollectionTargetPicker<VideoCollectionDto>(
    context: context,
    variant: presentation,
    drawerKey: const Key('pick-video-collection-bottom-sheet'),
    optionKeyPrefix: 'pick-collection-',
    watchCollections: (ref) => ref.watch(videoCollectionsOverviewProvider),
    idOf: (collection) => collection.id,
    nameOf: (collection) => collection.name,
    countTextOf: (collection) =>
        l10n.videoCollectionVideoCount(collection.itemCount),
    excludedCollectionId: excludedCollectionId,
    onCreate: (context, isDrawer) => showVideoCollectionDialog(
      context,
      presentation: _editorPresentation(isDrawer),
    ),
  );
}

/// 单选合集的返回值：`collectionId == null` 表示「不加入合集」。
/// 整个弹层取消时返回 `null`（与「不加入合集」区分）。
class VideoCollectionSelection {
  const VideoCollectionSelection(this.collectionId);

  final int? collectionId;
}

/// 单选一个视频合集（导入/下载表单用）：带搜索与「不加入合集」选项，取消返回 `null`。
Future<VideoCollectionSelection?> showPickVideoCollectionSingleDialog(
  BuildContext context, {
  required int? selectedCollectionId,
}) {
  return showAppAdaptiveModal<VideoCollectionSelection>(
    context: context,
    drawerKey: const Key('pick-video-collection-single-drawer'),
    desktopWidth: 420,
    mobileMaxHeightFactor: 0.7,
    showDesktopCloseButton: true,
    builder: (_) => _PickVideoCollectionSingleDialog(
      selectedCollectionId: selectedCollectionId,
    ),
  );
}

class _PickVideoCollectionSingleDialog extends ConsumerWidget {
  const _PickVideoCollectionSingleDialog({required this.selectedCollectionId});

  final int? selectedCollectionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final collectionsAsync = ref.watch(videoCollectionsOverviewProvider);
    return CollectionPickerResults<VideoCollectionDto>(
      collections: collectionsAsync,
      chrome: (
        keyPrefix: 'pick-video-collection-single',
        emptyMessage: l10n.videoCollectionsEmptyShort,
      ),
      nameOf: (collection) => collection.name,
      rowsBuilder: (context, visible) => [
        if (!(collectionsAsync.hasError && !collectionsAsync.hasValue))
          AppPickerIosRow(
            selected: selectedCollectionId == null,
            showCheckmark: true,
            onTap: () =>
                Navigator.of(context).pop(const VideoCollectionSelection(null)),
            title: l10n.videoNoCollection,
            optionKey: const Key('pick-video-collection-single-none'),
          ),
        for (final collection in visible)
          AppPickerIosRow(
            selected: selectedCollectionId == collection.id,
            showCheckmark: true,
            onTap: () => Navigator.of(
              context,
            ).pop(VideoCollectionSelection(collection.id)),
            title: collection.name,
            trailingText: collection.itemCount > 0
                ? '${collection.itemCount}'
                : null,
            optionKey: Key('pick-video-collection-single-${collection.id}'),
          ),
      ],
    );
  }
}
