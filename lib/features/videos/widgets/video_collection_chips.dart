import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/videos/data/video_dto.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_pill.dart';

/// 视频「所属合集」的可点击胶囊组。
class VideoCollectionChips extends StatelessWidget {
  const VideoCollectionChips({
    super.key,
    required this.collections,
    required this.onCollectionTap,
  });

  final List<VideoCollectionRef> collections;
  final ValueChanged<VideoCollectionRef> onCollectionTap;

  @override
  Widget build(BuildContext context) {
    if (collections.isEmpty) {
      return const SizedBox.shrink();
    }
    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);
    return Wrap(
      spacing: spacing.xs,
      runSpacing: spacing.xs,
      children: [for (final ref in collections) _buildChip(context, l10n, ref)],
    );
  }

  Widget _buildChip(
    BuildContext context,
    AppLocalizations l10n,
    VideoCollectionRef collection,
  ) {
    final label = collection.name.trim().isEmpty
        ? l10n.videoUnnamedCollection
        : collection.name;
    return AppPillButton(
      key: Key('video-collection-chip-${collection.id}'),
      label: label,
      tone: AppPillTone.neutral,
      size: AppPillSize.prominent,
      leading: const Icon(Icons.folder_outlined),
      onTap: () => onCollectionTap(collection),
      semanticLabel: l10n.videoViewCollectionSemantics(label),
    );
  }
}
