import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/features/movies/data/dto/thumbnails/movie_media_thumbnail_dto.dart';

/// 遥控页的缩略图列表（与播放器同源数据）。
final castRemoteThumbnailsProvider = FutureProvider.autoDispose
    .family<List<MovieMediaThumbnailDto>, int>((ref, mediaId) {
      return ref.watch(mediaApiProvider).getMediaThumbnails(mediaId: mediaId);
    });
