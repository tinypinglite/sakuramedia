import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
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
      if (mounted) _refresh();
    });
  }

  Future<void> _refresh() =>
      ref.read(clipCollectionsOverviewProvider.notifier).refresh();

  Future<void> _open(BuildContext context, ClipCollectionDto collection) {
    return context.push<void>(
      AppPaths.clipCollectionDetail(collection.id, mobile: widget.mobile),
    );
  }

  Future<void> _openEditor(
    BuildContext context, {
    ClipCollectionDto? collection,
  }) async {
    final saved = collection == null
        ? await showCreateClipCollectionDialog(
            context,
            presentation: _editorPresentation,
          )
        : await showEditClipCollectionDialog(
            context,
            collection: collection,
            presentation: _editorPresentation,
          );
    if (!mounted || saved == null) return;
    final notifier = ref.read(clipCollectionsOverviewProvider.notifier);
    final l10n = AppLocalizations.of(this.context);
    if (collection == null) {
      notifier.insertCollection(saved);
      showToast(l10n.clipCollectionCreatedToast, tone: AppToastTone.success);
    } else {
      notifier.replaceCollection(saved);
      showToast(l10n.commonSaved, tone: AppToastTone.success);
    }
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
      copy: CollectionListCopy(
        title: l10n.clipCollectionPageTitle,
        searchHint: l10n.clipCollectionSearchHint,
        createLabel: l10n.clipCollectionCreate,
        emptyMessage: widget.mobile
            ? l10n.clipCollectionEmptyMobile
            : l10n.clipCollectionEmptyDesktop,
        noMatchMessage: l10n.clipCollectionNoMatch,
        loadErrorMessage: l10n.clipCollectionLoadFailed,
      ),
      collections: ref.watch(clipCollectionsOverviewProvider),
      onRefresh: _refresh,
      placeholders: clipCollectionPlaceholders(count: widget.mobile ? 6 : 8),
      nameOf: (collection) => collection.name,
      cardBuilder: (context, collection) => CollectionCard(
        title: collection.name,
        count: collection.clipCount,
        countIcon: Icons.video_library_rounded,
        coverUrl: collection.coverImage?.origin,
        placeholderIcon: Icons.video_library_outlined,
        onTap: () => _open(context, collection),
        onEdit: () => _openEditor(context, collection: collection),
        onDelete: () => _delete(context, collection),
      ),
      onCreate: (context) => _openEditor(context),
    );
  }
}
