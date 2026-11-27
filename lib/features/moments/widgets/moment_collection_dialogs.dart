import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/features/media/data/media_point_dto.dart';
import 'package:sakuramedia/features/moments/data/moment_collection_dto.dart';
import 'package:sakuramedia/features/moments/providers/moment_collections_overview_provider.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/features/shared/widgets/collections/collection_editor_dialog.dart';
import 'package:sakuramedia/features/shared/widgets/collections/collection_membership_dialog.dart';
import 'package:sakuramedia/features/shared/widgets/collections/collection_target_picker.dart';

/// 新建 / 编辑合集：桌面走居中弹窗，移动走底部抽屉（`auto` 读 `AppPlatformScope`）。
Future<MomentCollectionDto?> showMomentCollectionEditor(
  BuildContext context, {
  MomentCollectionDto? collection,
}) {
  final l10n = AppLocalizations.of(context);
  final isEditing = collection != null;
  return showCollectionEditor<MomentCollectionDto>(
    context,
    config: CollectionEditorConfig<MomentCollectionDto>(
      presentation: CollectionEditorPresentation.adaptive,
      keyPrefix: 'moment-collection',
      copy: CollectionEditorCopy(
        title: isEditing
            ? l10n.momentCollectionEditTitle
            : l10n.momentCollectionCreateTitle,
        nameHint: l10n.momentCollectionNameHint,
        descriptionHint: l10n.momentCollectionDescriptionHint,
        nameRequiredMessage: l10n.momentCollectionNameRequired,
        submitLabel: isEditing ? l10n.commonSave : l10n.momentCreateAction,
      ),
      initialName: collection?.name ?? '',
      initialDescription: collection?.description ?? '',
      drawerKey: const Key('moment-collection-editor-drawer'),
      drawerMaxHeightFactor: 0.62,
      errorFallback: (l10n) =>
          isEditing ? l10n.momentErrorSaveFailed : l10n.momentErrorCreateFailed,
      onSubmit: (ref, name, description) {
        final api = ref.read(momentCollectionsApiProvider);
        if (collection == null) {
          return api.createCollection(name: name, description: description);
        }
        return api.updateCollection(
          collectionId: collection.id,
          payload: UpdateMomentCollectionPayload(
            name: name.trim(),
            description: description.trim(),
          ),
        );
      },
    ),
  );
}

/// 批量加入合集时选择一个目标合集。实际成员写入由调用方执行。
Future<MomentCollectionDto?> showPickMomentCollectionDialog(
  BuildContext context, {
  int? excludedCollectionId,
}) {
  final l10n = AppLocalizations.of(context);
  return showCollectionTargetPicker<MomentCollectionDto>(
    context: context,
    drawerKey: const Key('pick-moment-collection-bottom-sheet'),
    optionKeyPrefix: 'pick-moment-collection-',
    watchCollections: (ref) => ref.watch(momentCollectionsOverviewProvider),
    idOf: (collection) => collection.id,
    nameOf: (collection) => collection.name,
    countTextOf: (collection) => l10n.momentCountLabel(collection.pointCount),
    excludedCollectionId: excludedCollectionId,
    onCreate: (context, _) => showMomentCollectionEditor(context),
  );
}

/// 将单个时刻（或未收藏的缩略图）加入/移出合集。
Future<void> showAddToMomentCollectionDialog(
  BuildContext context, {
  int? pointId,
  int? mediaId,
  int? thumbnailId,
}) {
  assert(
    pointId != null || (mediaId != null && thumbnailId != null),
    'pointId or mediaId + thumbnailId is required',
  );
  final l10n = AppLocalizations.of(context);
  var resolvedPointId = pointId;
  return showCollectionMembershipDialog<MomentCollectionDto>(
    context: context,
    config: CollectionMembershipConfig<MomentCollectionDto>(
      keyPrefix: 'add-to-moment-collection',
      searchHint: l10n.momentCollectionSearchHint,
      createLabel: l10n.momentCollectionCreateTitle,
      emptyMessage: l10n.momentCollectionEmptyAddDialog,
      noMatchMessage: l10n.momentCollectionNoMatch,
      loadErrorFallback: l10n.momentErrorCollectionsLoadFailed,
      addErrorFallback: l10n.momentErrorAddToCollectionFailed,
      removeErrorFallback: l10n.momentErrorRemoveFromCollectionBriefFailed,
      loadCollections: (ref) =>
          ref.read(momentCollectionsOverviewProvider.future),
      loadSelectedIds: (ref) async {
        final currentPointId = resolvedPointId;
        if (currentPointId == null) {
          return <int>{};
        }
        final collections = await ref
            .read(momentCollectionsApiProvider)
            .getPointCollections(pointId: currentPointId);
        return collections.map((collection) => collection.id).toSet();
      },
      add: (ref, collectionId) async {
        final api = ref.read(momentCollectionsApiProvider);
        final broadcaster = ref.read(
          momentCollectionMutationEventsProvider.notifier,
        );
        MediaPointDto? createdPoint;
        try {
          if (resolvedPointId == null) {
            createdPoint = await ref
                .read(mediaApiProvider)
                .createMediaPoint(mediaId: mediaId!, thumbnailId: thumbnailId!);
            resolvedPointId = createdPoint.pointId;
          }
          await api.addPoint(
            collectionId: collectionId,
            pointId: resolvedPointId!,
          );
          broadcaster.reportChanged(collectionId);
        } catch (_) {
          if (createdPoint != null) {
            try {
              await ref
                  .read(mediaApiProvider)
                  .deleteMediaPoint(pointId: createdPoint.pointId);
            } catch (_) {
              // 加入合集失败时尽量回收刚创建的标记；原始错误仍反馈给用户。
            }
            resolvedPointId = null;
          }
          rethrow;
        }
      },
      remove: (ref, collectionId) async {
        final currentPointId = resolvedPointId;
        if (currentPointId == null) {
          return;
        }
        await ref
            .read(momentCollectionsApiProvider)
            .removePoint(collectionId: collectionId, pointId: currentPointId);
        ref
            .read(momentCollectionMutationEventsProvider.notifier)
            .reportChanged(collectionId);
      },
      createCollection: (context, ref) => showMomentCollectionEditor(context),
      idOf: (collection) => collection.id,
      nameOf: (collection) => collection.name,
      countOf: (collection) => collection.pointCount,
      optionKeyBuilder: (collectionId) =>
          Key('add-to-moment-collection-$collectionId'),
      dialogKey: const Key('add-to-moment-collection-dialog'),
      drawerKey: const Key('add-to-moment-collection-drawer'),
    ),
  );
}
