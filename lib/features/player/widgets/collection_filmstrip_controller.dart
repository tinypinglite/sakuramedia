import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:sakuramedia/features/movies/data/dto/listing/movie_list_item_dto.dart';
import 'package:sakuramedia/features/movies/data/dto/thumbnails/movie_media_thumbnail_dto.dart';

typedef CollectionEpisodeFrames =
    List<
      ({
        int offsetSeconds,
        MovieImageDto image,
        int mediaId,
        int thumbnailId,
        int? width,
        int? height,
      })
    >;

typedef CollectionEpisodeFrameLoader =
    Future<CollectionEpisodeFrames> Function(int episodeIndex);

CollectionEpisodeFrames mapMediaThumbnailsToEpisodeFrames(
  List<MovieMediaThumbnailDto> thumbnails,
) => [
  for (final thumbnail in thumbnails)
    (
      offsetSeconds: thumbnail.offsetSeconds,
      image: thumbnail.image,
      mediaId: thumbnail.mediaId,
      thumbnailId: thumbnail.thumbnailId,
      width: thumbnail.width,
      height: thumbnail.height,
    ),
];

/// 全局帧：归属集下标 + 集内相对秒数 + 图片。按 `(episodeIndex, offset)` 顺序排列。
@immutable
class CollectionFrame {
  const CollectionFrame({
    required this.episodeIndex,
    required this.offsetInEpisodeSeconds,
    required this.image,
    required this.mediaId,
    required this.thumbnailId,
    this.width,
    this.height,
  });

  final int episodeIndex;
  final int offsetInEpisodeSeconds;
  final MovieImageDto image;
  final int mediaId;
  final int thumbnailId;
  final int? width;
  final int? height;
}

/// 把整个合集的关键帧聚合成「一部完整长片」的全局缩略图序列。
class CollectionFilmstripController extends ChangeNotifier {
  CollectionFilmstripController({
    required int episodeCount,
    required CollectionEpisodeFrameLoader frameLoader,
  }) : _episodeCount = math.max(0, episodeCount),
       _frameLoader = frameLoader {
    _episodeFrames = List<List<CollectionFrame>?>.filled(
      _episodeCount,
      null,
      growable: false,
    );
    _episodeStartIndex = List<int>.filled(_episodeCount, 0, growable: false);
    _episodeOrder = List<int>.generate(_episodeCount, (index) => index);
  }

  final int _episodeCount;
  late final List<int> _episodeOrder;
  final CollectionEpisodeFrameLoader _frameLoader;
  late final List<List<CollectionFrame>?> _episodeFrames;
  late final List<int> _episodeStartIndex;

  List<CollectionFrame> _frames = const <CollectionFrame>[];
  List<MovieMediaThumbnailDto>? _thumbnailsCache;
  int _attemptedCount = 0;
  bool _started = false;
  bool _isDisposed = false;

  int? _currentEpisode;
  int _currentPositionSeconds = 0;

  final ValueNotifier<int?> activeIndex = ValueNotifier<int?>(null);

  int? _columns;
  bool _usesAutoColumns = true;
  bool _isScrollLocked = true;

  List<MovieMediaThumbnailDto> get thumbnails => _thumbnailsCache ??= _frames
      .map(
        (frame) => MovieMediaThumbnailDto(
          thumbnailId: frame.thumbnailId,
          mediaId: frame.mediaId,
          offsetSeconds: frame.offsetInEpisodeSeconds,
          image: frame.image,
          width: frame.width,
          height: frame.height,
        ),
      )
      .toList(growable: false);

  int get episodeCount => _episodeOrder.length;
  int get loadedEpisodeCount => _attemptedCount;
  bool get isLoading => _frames.isEmpty && _attemptedCount < episodeCount;
  int? get columns => _columns;
  bool get usesAutoColumns => _usesAutoColumns;
  bool get isScrollLocked => _isScrollLocked;

  Future<void> start({int priorityEpisode = 0}) async {
    if (_started || _isDisposed || _episodeCount == 0) {
      return;
    }
    _started = true;
    final order = <int>[
      if (priorityEpisode >= 0 && priorityEpisode < _episodeCount)
        priorityEpisode,
      for (var ep = 0; ep < _episodeCount; ep++)
        if (ep != priorityEpisode) ep,
    ];
    for (final ep in order) {
      if (_isDisposed) {
        return;
      }
      if (_episodeOrder.contains(ep)) {
        await _loadEpisode(ep);
      }
    }
  }

  Future<void> _loadEpisode(int episodeIndex) async {
    CollectionEpisodeFrames raw;
    try {
      raw = await _frameLoader(episodeIndex);
    } catch (_) {
      raw =
          const <
            ({
              int offsetSeconds,
              MovieImageDto image,
              int mediaId,
              int thumbnailId,
              int? width,
              int? height,
            })
          >[];
    }
    if (_isDisposed || !_episodeOrder.contains(episodeIndex)) {
      return;
    }
    final frames =
        raw
            .map(
              (frame) => CollectionFrame(
                episodeIndex: episodeIndex,
                offsetInEpisodeSeconds: frame.offsetSeconds,
                image: frame.image,
                mediaId: frame.mediaId,
                thumbnailId: frame.thumbnailId,
                width: frame.width,
                height: frame.height,
              ),
            )
            .toList(growable: false)
          ..sort(
            (a, b) =>
                a.offsetInEpisodeSeconds.compareTo(b.offsetInEpisodeSeconds),
          );
    _episodeFrames[episodeIndex] = frames;
    _attemptedCount++;
    _rebuild();
    _notifySafely();
  }

  void _rebuild() {
    final flat = <CollectionFrame>[];
    for (final ep in _episodeOrder) {
      _episodeStartIndex[ep] = flat.length;
      final bucket = _episodeFrames[ep];
      if (bucket != null) {
        flat.addAll(bucket);
      }
    }
    _frames = flat;
    _thumbnailsCache = null;
    _recomputeActive();
  }

  void updatePosition(int episodeIndex, int positionSeconds) {
    if (_isDisposed) {
      return;
    }
    _currentEpisode = episodeIndex >= 0 && episodeIndex < episodeCount
        ? _episodeOrder[episodeIndex]
        : null;
    _currentPositionSeconds = positionSeconds;
    _recomputeActive();
  }

  void _recomputeActive() {
    final ep = _currentEpisode;
    if (ep == null || ep < 0 || ep >= _episodeCount) {
      activeIndex.value = null;
      return;
    }
    final bucket = _episodeFrames[ep];
    if (bucket == null || bucket.isEmpty) {
      activeIndex.value = null;
      return;
    }
    int? local;
    for (var i = 0; i < bucket.length; i++) {
      if (bucket[i].offsetInEpisodeSeconds <= _currentPositionSeconds) {
        local = i;
      } else {
        break;
      }
    }
    activeIndex.value = local == null ? null : _episodeStartIndex[ep] + local;
  }

  ({int episodeIndex, int offsetSeconds})? resolveTarget(int globalIndex) {
    if (globalIndex < 0 || globalIndex >= _frames.length) {
      return null;
    }
    final frame = _frames[globalIndex];
    return (
      episodeIndex: _episodeOrder.indexOf(frame.episodeIndex),
      offsetSeconds: frame.offsetInEpisodeSeconds,
    );
  }

  void removeEpisode(int index) {
    if (_isDisposed || index < 0 || index >= episodeCount) {
      return;
    }
    final originalIndex = _episodeOrder.removeAt(index);
    if (_episodeFrames[originalIndex] != null) {
      _attemptedCount--;
    }
    _episodeFrames[originalIndex] = null;
    if (_currentEpisode == originalIndex) {
      _currentEpisode = null;
    }
    _rebuild();
    _notifySafely();
  }

  void applyAutoColumns(int columns) {
    if (!_usesAutoColumns || _columns == columns || _isDisposed) {
      return;
    }
    _columns = columns;
    _notifySafely();
  }

  void setColumns(int columns) {
    if (_isDisposed) {
      return;
    }
    _usesAutoColumns = false;
    _columns = columns;
    _notifySafely();
  }

  void toggleScrollLock() {
    if (_isDisposed) {
      return;
    }
    _isScrollLocked = !_isScrollLocked;
    _notifySafely();
  }

  void _notifySafely() {
    if (!_isDisposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    activeIndex.dispose();
    super.dispose();
  }
}
