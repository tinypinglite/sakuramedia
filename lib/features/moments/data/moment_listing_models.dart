import 'package:sakuramedia/core/format/media_timecode.dart';
import 'package:sakuramedia/features/movies/data/movie_list_item_dto.dart';
import 'package:sakuramedia/features/shared/data/collection_membership_filter.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';

export 'package:sakuramedia/features/shared/data/collection_membership_filter.dart'
    show CollectionMembershipFilter;

/// 时刻列表的排序/内容类型枚举、筛选 Record 与展示项模型（供时刻页与发现页复用）。

enum MomentSortOrder {
  latest(apiValue: 'created_at:desc'),
  earliest(apiValue: 'created_at:asc');

  const MomentSortOrder({required this.apiValue});

  final String apiValue;

  String label(AppLocalizations l10n) => switch (this) {
    MomentSortOrder.latest => l10n.momentSortLatest,
    MomentSortOrder.earliest => l10n.momentSortEarliest,
  };
}

enum MomentKindFilter {
  jav(apiValue: 'jav'),
  video(apiValue: 'video');

  const MomentKindFilter({required this.apiValue});

  final String apiValue;

  /// `JAV` 是内容类型代号，中英文一致，不进语言包。
  String label(AppLocalizations l10n) => switch (this) {
    MomentKindFilter.jav => 'JAV',
    MomentKindFilter.video => l10n.momentKindVideo,
  };
}

/// 时刻列表多维筛选 Record：结构值相等，驱动
/// `FilterablePagedAsyncNotifierMixin.applyFilterState` 的短路语义。
typedef MomentsFilter = ({
  MomentSortOrder sortOrder,
  MomentKindFilter kindFilter,
  CollectionMembershipFilter collectionMembership,
});

const MomentsFilter initialMomentsFilter = (
  sortOrder: MomentSortOrder.latest,
  kindFilter: MomentKindFilter.jav,
  collectionMembership: CollectionMembershipFilter.all,
);

class MomentListItem {
  const MomentListItem({
    required this.pointId,
    required this.mediaId,
    required this.movieNumber,
    this.videoItemId,
    required this.thumbnailId,
    required this.offsetSeconds,
    required this.image,
  });

  final int pointId;
  final int mediaId;
  // JAV 时刻带番号；视频时刻为 null（用 videoItemId 区分归属）。
  final String? movieNumber;
  final int? videoItemId;
  final int thumbnailId;
  final int offsetSeconds;
  final MovieImageDto? image;

  bool get isVideo => videoItemId != null && videoItemId! > 0;

  bool get hasSourceMovie =>
      !isVideo && movieNumber != null && movieNumber!.isNotEmpty;

  // 卡片标签 / 播放器标题 / 副标题统一走这里，避免多处各拼一遍导致 pointId / videoItemId 不一致。
  String localizedDisplayLabel(AppLocalizations l10n) {
    final number = movieNumber;
    if (number != null && number.isNotEmpty) {
      return number;
    }
    final videoId = videoItemId;
    if (videoId != null && videoId > 0) {
      return l10n.momentVideoLabel(videoId);
    }
    return l10n.momentLabel(pointId);
  }

  /// 卡片悬停面板的副信息：`JAV / 视频 · 时刻位置`；来源媒体已删除（[mediaId]
  /// <= 0）时补提示，与预览里的播放入口语义一致。
  String localizedHoverMeta(AppLocalizations l10n) {
    final kind = isVideo ? l10n.momentKindVideo : 'JAV';
    final buffer = StringBuffer(
      '$kind · ${formatMediaTimecode(offsetSeconds)}',
    );
    if (mediaId <= 0) {
      buffer.write(' · ${l10n.momentSourceDeleted}');
    }
    return buffer.toString();
  }
}
