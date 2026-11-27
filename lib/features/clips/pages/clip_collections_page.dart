import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/features/clips/data/clip_collection_dto.dart';
import 'package:sakuramedia/features/clips/providers/clip_collections_overview_provider.dart';
import 'package:sakuramedia/features/clips/providers/clip_mutation_events_provider.dart';
import 'package:sakuramedia/features/clips/widgets/clip_collection_dialogs.dart';
import 'package:sakuramedia/features/clips/widgets/clip_placeholders.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/widgets/base/feedback/app_confirm_dialog.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/features/shared/widgets/collections/collection_card.dart';
import 'package:sakuramedia/features/shared/widgets/collections/collection_editor_dialog.dart';
import 'package:sakuramedia/features/shared/widgets/collections/collection_list_content.dart';

/// 切片合集列表共享实现：桌面 / 移动只保留入口壳差异。
class ClipCollectionsContent extends ConsumerStatefulWidget {
  const ClipCollectionsContent({super.key, required this.mobile});

  final bool mobile;

  @override
  ConsumerState<ClipCollectionsContent> createState() =>
      _ClipCollectionsContentState();
}

class _ClipCollectionsContentState
    extends ConsumerState<ClipCollectionsContent> {
  bool _refreshScheduled = false;

  CollectionEditorPresentation get _editorPresentation => widget.mobile
      ? CollectionEditorPresentation.drawer
      : CollectionEditorPresentation.dialog;

  void _onMutation(ClipMutationChange _) {
    if (_refreshScheduled) return;
    _refreshScheduled = true;
    scheduleMicrotask(() {
      _refreshScheduled = false;
      if (!mounted) return;
      unawaited(ref.read(clipCollectionsOverviewProvider.notifier).refresh());
    });
  }

  Future<void> _refresh() {
    return ref.read(clipCollectionsOverviewProvider.notifier).refresh();
  }

  Future<void> _open(BuildContext context, ClipCollectionDto collection) {
    final route = widget.mobile
        ? MobileRoutes.clipCollectionDetail(collectionId: collection.id)
        : DesktopRoutes.clipCollectionDetail(collectionId: collection.id);
    return route.push<void>(context);
  }

  Future<void> _create(BuildContext context) async {
    final created = await showCreateClipCollectionDialog(
      context,
      presentation: _editorPresentation,
    );
    if (!mounted || created == null) return;
    ref
        .read(clipCollectionsOverviewProvider.notifier)
        .insertCollection(created);
    showToast(
      AppLocalizations.of(this.context).clipCollectionCreatedToast,
      tone: AppToastTone.success,
    );
  }

  Future<void> _edit(BuildContext context, ClipCollectionDto collection) async {
    final updated = await showEditClipCollectionDialog(
      context,
      collection: collection,
      presentation: _editorPresentation,
    );
    if (!mounted || updated == null) return;
    ref
        .read(clipCollectionsOverviewProvider.notifier)
        .replaceCollection(updated);
    showToast(
      AppLocalizations.of(this.context).commonSaved,
      tone: AppToastTone.success,
    );
  }

  Future<void> _delete(
    BuildContext context,
    ClipCollectionDto collection,
  ) async {
    final l10n = AppLocalizations.of(context);
    final trimmedName = collection.name.trim();
    final name = trimmedName.isEmpty
        ? l10n.clipCollectionUnnamed
        : '“$trimmedName”';
    final confirmed = await showAppConfirmDialog(
      context,
      title: l10n.clipCollectionDeleteTitle,
      message: l10n.clipCollectionDeleteMessage(name),
      danger: true,
      dialogKey: widget.mobile
          ? const Key('mobile-clip-collection-delete-drawer')
          : null,
      confirmLabel: l10n.commonDelete,
      confirmKey: widget.mobile
          ? const Key('mobile-clip-collection-delete-confirm-button')
          : const Key('clip-collection-delete-confirm-button'),
    );
    if (!mounted || !confirmed) return;
    try {
      await ref
          .read(clipCollectionsApiProvider)
          .deleteCollection(collectionId: collection.id);
      ref
          .read(clipCollectionsOverviewProvider.notifier)
          .removeCollection(collection.id);
      if (mounted) {
        showToast(l10n.clipCollectionDeletedToast, tone: AppToastTone.success);
      }
    } catch (error) {
      if (!mounted) return;
      showToast(
        apiErrorMessage(
          error,
          fallback: l10n.clipCollectionDeleteFailed,
          l10n: l10n,
        ),
        tone: AppToastTone.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AsyncValue<ClipMutationChange>>(clipMutationEventsProvider, (
      _,
      next,
    ) {
      if (next.value case final change?) {
        _onMutation(change);
      }
    });

    final l10n = AppLocalizations.of(context);
    return CollectionListContent<ClipCollectionDto>(
      mobile: widget.mobile,
      keyPrefix: widget.mobile ? 'mobile-clip-collections' : 'clip-collections',
      title: l10n.clipCollectionPageTitle,
      searchHint: l10n.clipCollectionSearchHint,
      createLabel: l10n.clipCollectionCreate,
      emptyDesktopMessage: l10n.clipCollectionEmptyDesktop,
      emptyMobileMessage: l10n.clipCollectionEmptyMobile,
      noMatchMessage: l10n.clipCollectionNoMatch,
      loadErrorMessage: l10n.clipCollectionLoadFailed,
      collections: ref.watch(clipCollectionsOverviewProvider),
      onRefresh: _refresh,
      placeholders: (mobile) =>
          clipCollectionPlaceholders(count: mobile ? 6 : 8),
      nameOf: (collection) => collection.name,
      cardBuilder:
          (
            context,
            collection, {
            required onTap,
            required onEdit,
            required onDelete,
          }) => CollectionCard(
            key: Key(
              '${widget.mobile ? 'mobile-' : ''}'
              'clip-collection-card-${collection.id}',
            ),
            tapKey: Key('clip-collection-card-tap-${collection.id}'),
            menuKey: Key('clip-collection-more-${collection.id}'),
            title: collection.name,
            count: collection.clipCount,
            countIcon: Icons.video_library_rounded,
            coverUrl: collection.coverImage?.origin,
            coverFit: BoxFit.cover,
            placeholderIcon: Icons.video_library_outlined,
            onTap: onTap,
            onEdit: onEdit,
            onDelete: onDelete,
          ),
      onOpen: _open,
      onCreate: _create,
      onEdit: _edit,
      onDelete: _delete,
    );
  }
}
