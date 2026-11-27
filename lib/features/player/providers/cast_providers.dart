import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/features/movies/data/dto/thumbnails/movie_media_thumbnail_dto.dart';
import 'package:sakuramedia/features/player/data/cast_models.dart';

/// 进行中的投屏会话（内存态，跨页面共享；App 重启后丢失）。
final castSessionControllerProvider =
    NotifierProvider<CastSessionController, CastSession?>(
      CastSessionController.new,
    );

class CastSessionController extends Notifier<CastSession?> {
  @override
  CastSession? build() => null;

  void start(CastSession session) => state = session;

  void clear() => state = null;
}

/// 遥控页的缩略图列表（与播放器同源数据）。
final castRemoteThumbnailsProvider = FutureProvider.autoDispose
    .family<List<MovieMediaThumbnailDto>, int>((ref, mediaId) {
      return ref.watch(mediaApiProvider).getMediaThumbnails(mediaId: mediaId);
    });
