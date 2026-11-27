import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/platform/app_platform.dart';
import 'package:sakuramedia/features/media_import/data/media_import_source.dart';
import 'package:sakuramedia/features/videos/data/video_dto.dart';
import 'package:sakuramedia/features/videos/providers/video_collections_overview_provider.dart';
import 'package:sakuramedia/features/videos/widgets/video_collection_dialogs.dart';
import 'package:sakuramedia/features/videos/widgets/video_collection_picker_field.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/widgets/base/overlays/app_adaptive_modal.dart';
import 'package:sakuramedia/features/shared/widgets/collections/collection_editor_dialog.dart';
import 'package:sakuramedia/widgets/domain/media_import/media_import_dialog_shell.dart';

const _videoImportBrowserHeight = 220.0;

/// Provider-neutral 视频导入表单结果。
class VideoImportRequest {
  const VideoImportRequest({
    required this.libraryId,
    required this.source,
    required this.sourceDisposition,
    required this.collectionId,
  });

  final int libraryId;
  final MediaImportSource source;
  final SourceDisposition sourceDisposition;
  final int? collectionId;
}

/// 打开视频导入对话框；用户确认后返回 [VideoImportRequest]，取消返回 `null`。
Future<VideoImportRequest?> showVideoImportDialog(BuildContext context) {
  return showAppAdaptiveModal<VideoImportRequest>(
    context: context,
    modalKey: const Key('video-import-modal'),
    desktopHeight: (MediaQuery.sizeOf(context).height - 48).clamp(640.0, 760.0),
    builder: (_) => const VideoImportDialog(),
  );
}

class VideoImportDialog extends ConsumerStatefulWidget {
  const VideoImportDialog({super.key});

  @override
  ConsumerState<VideoImportDialog> createState() => _VideoImportDialogState();
}

class _VideoImportDialogState extends ConsumerState<VideoImportDialog> {
  int? _collectionId;
  VideoCollectionDto? _createdCollection;

  Future<void> _pickCollection() async {
    final result = await showPickVideoCollectionSingleDialog(
      context,
      selectedCollectionId: _collectionId,
    );
    if (result == null || !mounted) {
      return;
    }
    setState(() => _collectionId = result.collectionId);
  }

  Future<void> _createCollection() async {
    final created = await showVideoCollectionDialog(
      context,
      presentation: AppPlatformScope.maybeOf(context) == AppPlatform.mobile
          ? CollectionEditorPresentation.bottomFormSheet
          : CollectionEditorPresentation.dialog,
    );
    if (created == null || !mounted) {
      return;
    }
    setState(() {
      _createdCollection = created;
      _collectionId = created.id;
    });
    // 同步 overview 缓存，嵌套的单选弹层复用同一份数据。
    await ref.read(videoCollectionsOverviewProvider.notifier).refresh();
  }

  @override
  Widget build(BuildContext context) {
    final collections =
        ref.watch(videoCollectionsOverviewProvider).value ??
        const <VideoCollectionDto>[];
    final l10n = AppLocalizations.of(context);
    return MediaImportDialogShell(
      title: l10n.videoImportTitle,
      submitLabel: l10n.videoImportStart,
      submitKey: const Key('video-import-submit-button'),
      allowFileSource: true,
      browserHeight: _videoImportBrowserHeight,
      extraFieldBuilder: (context, _) =>
          _buildCollectionField(context, collections),
      onSubmit: (submission) {
        Navigator.of(context).pop(
          VideoImportRequest(
            libraryId: submission.library.id,
            source: submission.source,
            sourceDisposition: submission.disposition,
            collectionId: _collectionId,
          ),
        );
      },
    );
  }

  Widget _buildCollectionField(
    BuildContext context,
    List<VideoCollectionDto> collections,
  ) {
    String? selectedName;
    if (_collectionId != null) {
      selectedName =
          collections
              .where((collection) => collection.id == _collectionId)
              .firstOrNull
              ?.name ??
          (_createdCollection?.id == _collectionId
              ? _createdCollection!.name
              : AppLocalizations.of(context).videoSelectedCollection);
    }
    return VideoCollectionPickerField(
      valueLabel: selectedName,
      onTap: _pickCollection,
      onCreate: _createCollection,
      fieldKey: const Key('video-import-collection-field'),
      createButtonKey: const Key('video-import-create-collection-button'),
    );
  }
}
