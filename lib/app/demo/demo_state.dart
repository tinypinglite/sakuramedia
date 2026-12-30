import 'package:sakuramedia/app/demo/demo_catalog.dart';

/// 在线交互式 Demo 的内存数据实体与状态容器。
///
/// 所有修改（订阅、收藏、评分、时刻、切片、播放列表、选源规则等）均在内存实时生效，
/// 支持一键 [reset] 恢复初始数据；响应 JSON 统一按请求头 `Accept-Language` 双语输出。

class DemoMovieRecord {
  DemoMovieRecord({
    required this.id,
    required this.movieNumber,
    required this.titleZh,
    required this.titleEn,
    required this.summaryZh,
    required this.summaryEn,
    required this.posterIndex,
    required this.releaseDate,
    required this.durationMinutes,
    required this.heat,
    required this.seriesIndex,
    required this.makerIndex,
    required this.directorIndex,
    required this.actorIds,
    required this.tagIds,
    required this.isSubscribed,
    required this.isBlacklisted,
    required this.isCollection,
    required this.watched,
    required this.mediaId,
    required this.videoSource,
    required this.libraryId,
    required this.mediaTagIds,
    this.lastPositionSeconds,
    this.lastWatchedAt,
    this.subscriptionStatus = 'pending',
    this.attemptCount = 0,
  });

  final int id;
  final String movieNumber;
  String titleZh;
  String titleEn;
  String summaryZh;
  String summaryEn;
  final int posterIndex;
  final String releaseDate;
  final int durationMinutes;
  final int heat;
  final int seriesIndex;
  final int makerIndex;
  final int directorIndex;
  final List<int> actorIds;
  final List<int> tagIds;
  bool isSubscribed;
  bool isBlacklisted;
  bool isCollection;
  bool watched;
  final int? mediaId;
  final DemoVideoSource? videoSource;
  final int? libraryId;
  final List<int> mediaTagIds;
  int? lastPositionSeconds;
  String? lastWatchedAt;
  String subscriptionStatus;
  int attemptCount;

  bool get canPlay => mediaId != null && videoSource != null;

  String title(bool isEn) => isEn ? titleEn : titleZh;
  String summary(bool isEn) => isEn ? summaryEn : summaryZh;
}

class DemoActorRecord {
  DemoActorRecord({
    required this.id,
    required this.nameZh,
    required this.nameEn,
    required this.aliasZh,
    required this.aliasEn,
    required this.avatarPath,
    required this.age,
    required this.birthday,
    required this.heightCm,
    required this.bustCm,
    required this.waistCm,
    required this.hipsCm,
    required this.cup,
    required this.birthplaceZh,
    required this.birthplaceEn,
    required this.bloodType,
    required this.isSubscribed,
    this.displayNameOverride,
  });

  final int id;
  String nameZh;
  String nameEn;
  String aliasZh;
  String aliasEn;
  String? avatarPath;
  int? age;
  String? birthday;
  int? heightCm;
  int? bustCm;
  int? waistCm;
  int? hipsCm;
  String? cup;
  String? birthplaceZh;
  String? birthplaceEn;
  String? bloodType;
  bool isSubscribed;
  String? displayNameOverride;

  String displayName(bool isEn) {
    final override = displayNameOverride?.trim();
    if (override != null && override.isNotEmpty) {
      return override;
    }
    return isEn ? nameEn : nameZh;
  }
}

class DemoPointRecord {
  DemoPointRecord({
    required this.pointId,
    required this.mediaId,
    required this.thumbnailId,
    required this.offsetSeconds,
    required this.imageOrigin,
    required this.createdAt,
    this.movieNumber,
    this.videoItemId,
  });

  final int pointId;
  final int mediaId;
  final int thumbnailId;
  final int offsetSeconds;
  final String imageOrigin;
  final String createdAt;
  final String? movieNumber;
  final int? videoItemId;
}

class DemoMomentCollectionRecord {
  DemoMomentCollectionRecord({
    required this.id,
    required this.nameZh,
    required this.nameEn,
    required this.descriptionZh,
    required this.descriptionEn,
    required this.pointIds,
    required this.createdAt,
    required this.updatedAt,
  });

  final int id;
  String nameZh;
  String nameEn;
  String descriptionZh;
  String descriptionEn;
  final List<int> pointIds;
  final String createdAt;
  String updatedAt;

  String name(bool isEn) => isEn ? nameEn : nameZh;
  String description(bool isEn) => isEn ? descriptionEn : descriptionZh;
}

class DemoClipRecord {
  DemoClipRecord({
    required this.clipId,
    required this.mediaId,
    required this.movieNumber,
    required this.startOffsetSeconds,
    required this.endOffsetSeconds,
    required this.titleZh,
    required this.titleEn,
    required this.videoSource,
    required this.coverOrigin,
    required this.createdAt,
  });

  final int clipId;
  final int mediaId;
  final String? movieNumber;
  final int startOffsetSeconds;
  final int endOffsetSeconds;
  String titleZh;
  String titleEn;
  final DemoVideoSource videoSource;
  final String coverOrigin;
  final String createdAt;

  int get durationSeconds =>
      (endOffsetSeconds - startOffsetSeconds).clamp(5, 600);

  int get fileSizeBytes => durationSeconds * 420000;

  String title(bool isEn) => isEn ? titleEn : titleZh;
}

class DemoClipCollectionRecord {
  DemoClipCollectionRecord({
    required this.id,
    required this.nameZh,
    required this.nameEn,
    required this.descriptionZh,
    required this.descriptionEn,
    required this.clipIds,
    required this.createdAt,
    required this.updatedAt,
  });

  final int id;
  String nameZh;
  String nameEn;
  String descriptionZh;
  String descriptionEn;
  final List<int> clipIds;
  final String createdAt;
  String updatedAt;

  String name(bool isEn) => isEn ? nameEn : nameZh;
  String description(bool isEn) => isEn ? descriptionEn : descriptionZh;
}

class DemoPlaylistRecord {
  DemoPlaylistRecord({
    required this.id,
    required this.nameZh,
    required this.nameEn,
    required this.kind,
    required this.descriptionZh,
    required this.descriptionEn,
    required this.isSystem,
    required this.isMutable,
    required this.isDeletable,
    required this.movieNumbers,
    required this.createdAt,
    required this.updatedAt,
    this.smartFilter,
  });

  final int id;
  String nameZh;
  String nameEn;
  final String kind;
  String descriptionZh;
  String descriptionEn;
  final bool isSystem;
  final bool isMutable;
  final bool isDeletable;
  final List<String> movieNumbers;
  final String createdAt;
  String updatedAt;
  Map<String, dynamic>? smartFilter;

  bool get isSmart => kind == 'smart';
  String name(bool isEn) => isEn ? nameEn : nameZh;
  String description(bool isEn) => isEn ? descriptionEn : descriptionZh;
}

class DemoVideoItemRecord {
  DemoVideoItemRecord({
    required this.id,
    required this.mediaId,
    required this.titleZh,
    required this.titleEn,
    required this.summaryZh,
    required this.summaryEn,
    required this.videoSource,
    required this.coverOrigin,
    required this.createdAt,
  });

  final int id;
  final int mediaId;
  String titleZh;
  String titleEn;
  String summaryZh;
  String summaryEn;
  final DemoVideoSource videoSource;
  final String coverOrigin;
  final String createdAt;

  String title(bool isEn) => isEn ? titleEn : titleZh;
  String summary(bool isEn) => isEn ? summaryEn : summaryZh;
}

class DemoVideoCollectionRecord {
  DemoVideoCollectionRecord({
    required this.id,
    required this.nameZh,
    required this.nameEn,
    required this.descriptionZh,
    required this.descriptionEn,
    required this.videoIds,
    required this.createdAt,
    required this.updatedAt,
  });

  final int id;
  String nameZh;
  String nameEn;
  String descriptionZh;
  String descriptionEn;
  final List<int> videoIds;
  final String createdAt;
  String updatedAt;

  String name(bool isEn) => isEn ? nameEn : nameZh;
  String description(bool isEn) => isEn ? descriptionEn : descriptionZh;
}

class DemoRatingDimensionRecord {
  DemoRatingDimensionRecord({
    required this.id,
    required this.nameZh,
    required this.nameEn,
    this.minValue = 1,
    this.maxValue = 5,
    this.weight = 1,
  });

  final int id;
  String nameZh;
  String nameEn;
  int minValue;
  int maxValue;
  double weight;

  String name(bool isEn) => isEn ? nameEn : nameZh;
}

class DemoNotificationRecord {
  DemoNotificationRecord({
    required this.id,
    required this.category,
    required this.titleZh,
    required this.titleEn,
    required this.contentZh,
    required this.contentEn,
    required this.isRead,
    required this.createdAt,
  });

  final int id;
  final String category;
  final String titleZh;
  final String titleEn;
  final String contentZh;
  final String contentEn;
  bool isRead;
  final String createdAt;
}

class DemoMediaTagRecord {
  DemoMediaTagRecord({
    required this.id,
    required this.nameZh,
    required this.nameEn,
    required this.includeTerms,
    required this.excludeTerms,
    required this.enabled,
  });

  final int id;
  String nameZh;
  String nameEn;
  List<String> includeTerms;
  List<String> excludeTerms;
  bool enabled;

  String name(bool isEn) => isEn ? nameEn : nameZh;
}

class DemoState {
  DemoState() {
    reset();
  }

  late List<DemoMovieRecord> movies;
  late List<DemoActorRecord> actors;
  late List<DemoPointRecord> points;
  late List<DemoMomentCollectionRecord> momentCollections;
  late List<DemoClipRecord> clips;
  late List<DemoClipCollectionRecord> clipCollections;
  late List<DemoPlaylistRecord> playlists;
  late List<DemoVideoItemRecord> videos;
  late List<DemoVideoCollectionRecord> videoCollections;
  late List<DemoRatingDimensionRecord> ratingDimensions;
  late Map<String, Map<int, int>> movieRatings;
  late List<DemoNotificationRecord> notifications;
  late List<DemoMediaTagRecord> mediaTags;
  late List<({String entityType, String targetId, String viewedAt})>
  viewHistory;
  late Map<String, dynamic> selectionPolicyRules;
  late int selectionPolicyVersion;
  late String accountLanguage;
  late Map<String, dynamic> configValues;
  late Map<String, dynamic> strmSettings;
  late Map<String, dynamic> movieTranslationSettings;
  late List<Map<String, dynamic>> apiKeys;

  int _nextId = 5000;
  int nextId() => ++_nextId;

  void reset() {
    _nextId = 5000;
    accountLanguage = 'zh-CN';

    actors = <DemoActorRecord>[
      for (final seed in kDemoActorSeeds)
        DemoActorRecord(
          id: seed.id,
          nameZh: seed.nameZh,
          nameEn: seed.nameEn,
          aliasZh: seed.aliasZh,
          aliasEn: seed.aliasEn,
          avatarPath: seed.avatarPath(),
          age: seed.age,
          birthday: seed.birthday,
          heightCm: seed.heightCm,
          bustCm: seed.bustCm,
          waistCm: seed.waistCm,
          hipsCm: seed.hipsCm,
          cup: seed.cup,
          birthplaceZh: seed.birthplaceZh,
          birthplaceEn: seed.birthplaceEn,
          bloodType: seed.bloodType,
          isSubscribed: seed.initialSubscribed,
        ),
    ];

    movies = <DemoMovieRecord>[];
    for (var i = 0; i < kDemoMovieNumbers.length; i++) {
      final playable = i < 18;
      final source = playable
          ? kDemoVideoSources[i % kDemoVideoSources.length]
          : null;
      final mediaId = playable ? 101 + i : null;
      final actor1 = actors[i % actors.length].id;
      final actor2 = actors[(i + 1) % actors.length].id;
      final actorList = i % 3 == 0 ? <int>[actor1] : <int>[actor1, actor2];
      final tags = <int>[
        kDemoTagSeeds[i % kDemoTagSeeds.length].id,
        kDemoTagSeeds[(i + 2) % kDemoTagSeeds.length].id,
        kDemoTagSeeds[(i + 5) % kDemoTagSeeds.length].id,
      ];
      final month = ((i % 10) + 1).toString().padLeft(2, '0');
      final day = (((i * 3) % 27) + 1).toString().padLeft(2, '0');
      final subStatus = switch (i) {
        0 || 1 || 2 || 3 => 'imported',
        18 || 19 => 'downloading',
        20 || 21 => 'missing',
        22 => 'pending',
        _ => 'imported',
      };
      movies.add(
        DemoMovieRecord(
          id: i + 1,
          movieNumber: kDemoMovieNumbers[i],
          titleZh: kDemoMovieTitlesZh[i],
          titleEn: kDemoMovieTitlesEn[i],
          summaryZh: kDemoSummariesZh[i % kDemoSummariesZh.length],
          summaryEn: kDemoSummariesEn[i % kDemoSummariesEn.length],
          posterIndex: i,
          releaseDate: '2026-$month-$day',
          durationMinutes: source != null
              ? (source.durationSeconds / 60).ceil().clamp(1, 180)
              : 118 + (i % 4) * 8,
          heat: 96 - (i * 2) % 24,
          seriesIndex: i % kDemoSeriesNames.length,
          makerIndex: i % kDemoMakerNames.length,
          directorIndex: i % kDemoDirectorNames.length,
          actorIds: actorList,
          tagIds: tags,
          isSubscribed: i < 4 || i >= 18 || i % 5 == 0,
          isBlacklisted: false,
          isCollection: i == 7 || i == 15,
          watched: i < 3,
          mediaId: mediaId,
          videoSource: source,
          libraryId: playable ? (i % 3 == 2 ? 2 : 1) : null,
          mediaTagIds: playable
              ? <int>[1, if (i % 2 == 0) 2, if (i % 4 == 0) 3]
              : <int>[],
          lastPositionSeconds: i < 4 ? <int>[180, 120, 90, 12][i] : null,
          lastWatchedAt: i < 4 ? '2026-12-1${4 - i}T20:15:00Z' : null,
          subscriptionStatus: subStatus,
          attemptCount: subStatus == 'missing' ? 3 : (subStatus == 'pending' ? 0 : 1),
        ),
      );
    }

    ratingDimensions = <DemoRatingDimensionRecord>[
      DemoRatingDimensionRecord(id: 1, nameZh: '剧情', nameEn: 'Story'),
      DemoRatingDimensionRecord(id: 2, nameZh: '画面', nameEn: 'Cinematography'),
      DemoRatingDimensionRecord(id: 3, nameZh: '氛围', nameEn: 'Atmosphere'),
    ];
    movieRatings = <String, Map<int, int>>{
      'SKR-042': <int, int>{1: 5, 2: 5, 3: 4},
      'LUM-108': <int, int>{1: 4, 2: 5, 3: 5},
      'NRT-215': <int, int>{1: 4, 2: 4, 3: 5},
      'KZE-019': <int, int>{1: 5, 2: 5, 3: 5},
    };

    mediaTags = <DemoMediaTagRecord>[
      DemoMediaTagRecord(
        id: 1,
        nameZh: '高清源',
        nameEn: 'HD Source',
        includeTerms: <String>['4K', '2160p', '1080p', '720p'],
        excludeTerms: <String>['480p'],
        enabled: true,
      ),
      DemoMediaTagRecord(
        id: 2,
        nameZh: '中文字幕',
        nameEn: 'Chinese Sub',
        includeTerms: <String>['-C', '中字', 'CHS'],
        excludeTerms: <String>[],
        enabled: true,
      ),
      DemoMediaTagRecord(
        id: 3,
        nameZh: '精选收藏',
        nameEn: 'Curated',
        includeTerms: <String>['Remaster', 'Director'],
        excludeTerms: <String>[],
        enabled: true,
      ),
    ];

    videos = <DemoVideoItemRecord>[
      DemoVideoItemRecord(
        id: 201,
        mediaId: 301,
        titleZh: 'Tears of Steel · 科幻实拍短片 (12:14)',
        titleEn: 'Tears of Steel · Live-Action Sci-Fi Short (12:14)',
        summaryZh: 'Blender Foundation 开源实拍科幻短片（CC BY 3.0），完整 12 分钟长片用于演示独立视频与连播时间轴。',
        summaryEn: 'Blender Foundation live-action sci-fi short (CC BY 3.0), full 12-minute runtime for PornBox & stitched playback demo.',
        videoSource: kDemoVideoTos,
        coverOrigin: kDemoVideoTos.thumbnailPath(180),
        createdAt: '2026-12-10T10:00:00Z',
      ),
      DemoVideoItemRecord(
        id: 202,
        mediaId: 302,
        titleZh: 'Big Buck Bunny · 林间光影全片 (09:56)',
        titleEn: 'Big Buck Bunny · Woodland Short Film (09:56)',
        summaryZh: 'Blender Institute 开源动画短片（CC BY 3.0），完整 9 分 56 秒。',
        summaryEn: 'Blender Institute open animated short (CC BY 3.0), full 9m56s runtime.',
        videoSource: kDemoVideoBbb,
        coverOrigin: kDemoVideoBbb.thumbnailPath(150),
        createdAt: '2026-12-11T11:30:00Z',
      ),
      DemoVideoItemRecord(
        id: 203,
        mediaId: 303,
        titleZh: 'Elephants Dream · 机械迷城全片 (10:53)',
        titleEn: 'Elephants Dream · Surreal Machinery (10:53)',
        summaryZh: '首部开源动画短片（CC BY 2.5），10 分 53 秒。',
        summaryEn: 'First Blender open movie (CC BY 2.5), 10m53s runtime.',
        videoSource: kDemoVideoEd,
        coverOrigin: kDemoVideoEd.thumbnailPath(165),
        createdAt: '2026-12-12T15:00:00Z',
      ),
      DemoVideoItemRecord(
        id: 204,
        mediaId: 304,
        titleZh: 'Sintel · 720P 高清预告短片 (00:52)',
        titleEn: 'Sintel · 720p HD Trailer (00:52)',
        summaryZh: '720P 高清预告短片（CC BY 3.0），秒开体验。',
        summaryEn: 'Crisp 720p trailer (CC BY 3.0) for instant playback testing.',
        videoSource: kDemoVideoSintel,
        coverOrigin: kDemoVideoSintel.thumbnailPath(24),
        createdAt: '2026-12-13T18:20:00Z',
      ),
    ];

    videoCollections = <DemoVideoCollectionRecord>[
      DemoVideoCollectionRecord(
        id: 1,
        nameZh: '开源电影精选合集',
        nameEn: 'Open Cinema Showcase',
        descriptionZh: '四部 CC 协议完整短片合集，点击连播可体验无缝拼接时间轴与跨片缩略图跳转。',
        descriptionEn: 'Four CC-licensed films stitched into one seamless multi-video timeline.',
        videoIds: <int>[201, 202, 203, 204],
        createdAt: '2026-12-10T12:00:00Z',
        updatedAt: '2026-12-14T09:00:00Z',
      ),
    ];

    // Pre-seeded moments pointing to real extracted video thumbnails!
    points = <DemoPointRecord>[
      DemoPointRecord(
        pointId: 601,
        mediaId: 101,
        movieNumber: 'SKR-042',
        thumbnailId: thumbnailIdFor(101, 7), // 120s
        offsetSeconds: 120,
        imageOrigin: kDemoVideoTos.thumbnailPath(120),
        createdAt: '2026-12-13T21:10:00Z',
      ),
      DemoPointRecord(
        pointId: 602,
        mediaId: 101,
        movieNumber: 'SKR-042',
        thumbnailId: thumbnailIdFor(101, 19), // 300s
        offsetSeconds: 300,
        imageOrigin: kDemoVideoTos.thumbnailPath(300),
        createdAt: '2026-12-13T21:15:00Z',
      ),
      DemoPointRecord(
        pointId: 603,
        mediaId: 101,
        movieNumber: 'SKR-042',
        thumbnailId: thumbnailIdFor(101, 31), // 480s
        offsetSeconds: 480,
        imageOrigin: kDemoVideoTos.thumbnailPath(480),
        createdAt: '2026-12-13T21:20:00Z',
      ),
      DemoPointRecord(
        pointId: 604,
        mediaId: 102,
        movieNumber: 'LUM-108',
        thumbnailId: thumbnailIdFor(102, 9), // 150s
        offsetSeconds: 150,
        imageOrigin: kDemoVideoBbb.thumbnailPath(150),
        createdAt: '2026-12-13T22:00:00Z',
      ),
      DemoPointRecord(
        pointId: 605,
        mediaId: 103,
        movieNumber: 'NRT-215',
        thumbnailId: thumbnailIdFor(103, 13), // 210s
        offsetSeconds: 210,
        imageOrigin: kDemoVideoEd.thumbnailPath(210),
        createdAt: '2026-12-14T08:30:00Z',
      ),
      DemoPointRecord(
        pointId: 606,
        mediaId: 104,
        movieNumber: 'KZE-019',
        thumbnailId: thumbnailIdFor(104, 5), // 24s
        offsetSeconds: 24,
        imageOrigin: kDemoVideoSintel.thumbnailPath(24),
        createdAt: '2026-12-14T09:15:00Z',
      ),
    ];

    momentCollections = <DemoMomentCollectionRecord>[
      DemoMomentCollectionRecord(
        id: 1,
        nameZh: '高能名场面',
        nameEn: 'Highlight Frames',
        descriptionZh: '精选关键时刻帧，点击即可直接跳到对应秒数起播。',
        descriptionEn: 'Curated key frames—click any card to jump straight to that timestamp.',
        pointIds: <int>[601, 602, 604, 606],
        createdAt: '2026-12-13T21:30:00Z',
        updatedAt: '2026-12-14T09:20:00Z',
      ),
      DemoMomentCollectionRecord(
        id: 2,
        nameZh: '光影构图参考',
        nameEn: 'Cinematography Shots',
        descriptionZh: '夜景与建筑构图收藏。',
        descriptionEn: 'Night lighting and architectural frames.',
        pointIds: <int>[603, 605],
        createdAt: '2026-12-14T08:40:00Z',
        updatedAt: '2026-12-14T09:20:00Z',
      ),
    ];

    clips = <DemoClipRecord>[
      DemoClipRecord(
        clipId: 701,
        mediaId: 101,
        movieNumber: 'SKR-042',
        startOffsetSeconds: 120,
        endOffsetSeconds: 210,
        titleZh: '阿姆斯特丹大桥序幕',
        titleEn: 'Amsterdam Bridge Opening',
        videoSource: kDemoVideoTos,
        coverOrigin: kDemoVideoTos.thumbnailPath(150),
        createdAt: '2026-12-13T21:40:00Z',
      ),
      DemoClipRecord(
        clipId: 702,
        mediaId: 101,
        movieNumber: 'SKR-042',
        startOffsetSeconds: 360,
        endOffsetSeconds: 450,
        titleZh: '实验室光影对峙',
        titleEn: 'Lab Standoff Sequence',
        videoSource: kDemoVideoTos,
        coverOrigin: kDemoVideoTos.thumbnailPath(390),
        createdAt: '2026-12-13T21:55:00Z',
      ),
      DemoClipRecord(
        clipId: 703,
        mediaId: 102,
        movieNumber: 'LUM-108',
        startOffsetSeconds: 150,
        endOffsetSeconds: 240,
        titleZh: '清晨草地追逐片段',
        titleEn: 'Morning Meadow Chase',
        videoSource: kDemoVideoBbb,
        coverOrigin: kDemoVideoBbb.thumbnailPath(180),
        createdAt: '2026-12-14T08:10:00Z',
      ),
      DemoClipRecord(
        clipId: 704,
        mediaId: 104,
        movieNumber: 'KZE-019',
        startOffsetSeconds: 12,
        endOffsetSeconds: 44,
        titleZh: '雪原启程高光预告',
        titleEn: 'Snowfield Journey Teaser',
        videoSource: kDemoVideoSintel,
        coverOrigin: kDemoVideoSintel.thumbnailPath(28),
        createdAt: '2026-12-14T09:30:00Z',
      ),
    ];

    clipCollections = <DemoClipCollectionRecord>[
      DemoClipCollectionRecord(
        id: 7,
        nameZh: '黄昏光影精选',
        nameEn: 'Golden Hour Reels',
        descriptionZh: '精选高光切片合集，支持合集连播与悬停多帧预览。',
        descriptionEn: 'Curated highlight clips with continuous collection playback.',
        clipIds: <int>[701, 702, 703, 704],
        createdAt: '2026-12-13T22:00:00Z',
        updatedAt: '2026-12-14T09:35:00Z',
      ),
      DemoClipCollectionRecord(
        id: 8,
        nameZh: '科幻名场面',
        nameEn: 'Sci-Fi Highlights',
        descriptionZh: 'Tears of Steel 精彩桥段剪辑。',
        descriptionEn: 'Selected sequences from Tears of Steel.',
        clipIds: <int>[701, 702],
        createdAt: '2026-12-14T09:00:00Z',
        updatedAt: '2026-12-14T09:35:00Z',
      ),
    ];

    playlists = <DemoPlaylistRecord>[
      DemoPlaylistRecord(
        id: 9,
        nameZh: '最近播放',
        nameEn: 'Recently Played',
        kind: 'recently_played',
        descriptionZh: '系统自动维护的最近播放影片记录',
        descriptionEn: 'Automatically maintained recently played movies',
        isSystem: true,
        isMutable: false,
        isDeletable: false,
        movieNumbers: <String>[
          'SKR-042',
          'LUM-108',
          'NRT-215',
          'KZE-019',
          'HBR-304',
          'MZK-088',
        ],
        createdAt: '2026-01-01T00:00:00Z',
        updatedAt: '2026-12-14T09:40:00Z',
      ),
      DemoPlaylistRecord(
        id: 10,
        nameZh: '收藏',
        nameEn: 'Favorites',
        kind: 'favorites',
        descriptionZh: '我的喜爱影片清单',
        descriptionEn: 'My favorite movies',
        isSystem: true,
        isMutable: true,
        isDeletable: false,
        movieNumbers: <String>[
          'SKR-042',
          'LUM-108',
          'KZE-019',
          'AOR-126',
          'YKR-073',
        ],
        createdAt: '2026-01-01T00:00:00Z',
        updatedAt: '2026-12-14T09:40:00Z',
      ),
      DemoPlaylistRecord(
        id: 11,
        nameZh: '周末精选',
        nameEn: 'Weekend Picks',
        kind: 'custom',
        descriptionZh: '适合周末夜晚重温的高分氛围佳作',
        descriptionEn: 'Atmospheric picks curated for a relaxed weekend night',
        isSystem: false,
        isMutable: true,
        isDeletable: true,
        movieNumbers: <String>['SKR-042', 'NRT-215', 'MZK-088', 'KMR-209'],
        createdAt: '2026-11-18T14:00:00Z',
        updatedAt: '2026-12-14T09:40:00Z',
      ),
      DemoPlaylistRecord(
        id: 12,
        nameZh: '高热度可播智能清单',
        nameEn: 'High-Heat Playable (Smart)',
        kind: 'smart',
        descriptionZh: '按筛选条件实时计算：可播放且热度 ≥ 85',
        descriptionEn: 'Live computed smart list: playable with heat >= 85',
        isSystem: false,
        isMutable: false,
        isDeletable: true,
        movieNumbers: <String>[],
        smartFilter: <String, dynamic>{
          'statuses': <String>['playable'],
          'heat_min': 85,
          'sort': 'heat:desc',
        },
        createdAt: '2026-11-25T16:00:00Z',
        updatedAt: '2026-12-14T09:40:00Z',
      ),
    ];

    viewHistory = <({String entityType, String targetId, String viewedAt})>[
      (entityType: 'movie', targetId: 'SKR-042', viewedAt: '2026-12-14T09:30:00Z'),
      (entityType: 'movie', targetId: 'LUM-108', viewedAt: '2026-12-14T09:10:00Z'),
      (entityType: 'movie', targetId: 'NRT-215', viewedAt: '2026-12-13T22:45:00Z'),
      (entityType: 'movie', targetId: 'KZE-019', viewedAt: '2026-12-13T21:15:00Z'),
      (entityType: 'actor', targetId: '91', viewedAt: '2026-12-13T20:50:00Z'),
    ];

    selectionPolicyVersion = 3;
    selectionPolicyRules = <String, dynamic>{
      'schema_version': 1,
      'indexer_kinds': <String>[],
      'indexer_names': <String>[],
      'min_size_bytes': 1024 * 1024 * 1024, // 1 GB
      'max_size_bytes': 20 * 1024 * 1024 * 1024, // 20 GB
      'min_seeders': 5,
      'max_age_days': null,
      'match_title': true,
      'match_description': true,
      'required_groups': <Map<String, dynamic>>[],
      'excluded_terms': <String>['VR', 'SBS'],
      'preferred_groups': <Map<String, dynamic>>[
        <String, dynamic>{
          'label': '4K + 中文字幕',
          'terms': <String>['4K', '中字', '-C'],
        },
        <String, dynamic>{
          'label': '无码 / 流出',
          'terms': <String>['Uncensored', 'UC', 'Leaked'],
        },
      ],
      'ranking': <String>['indexer_priority', 'seeders_desc', 'size_desc'],
      'indexer_priority_names': <String>['M-Team PT', 'Sukebei BT'],
    };

    notifications = <DemoNotificationRecord>[
      DemoNotificationRecord(
        id: 1,
        category: 'media',
        titleZh: '缩略图索引已就绪',
        titleEn: 'Thumbnail index ready',
        contentZh: '4 部演示长片共 142 张关键帧缩略图已建立视觉索引，可立即体验点击跳帧、按 B 收藏时刻与以图搜片。',
        contentEn: '142 real keyframe thumbnails across 4 CC films are indexed for instant seek, B-key Moments, and frame search.',
        isRead: false,
        createdAt: '2026-12-14T09:00:00Z',
      ),
      DemoNotificationRecord(
        id: 2,
        category: 'subscription',
        titleZh: '追片订阅已命中候选资源',
        titleEn: 'Subscription matched candidates',
        contentZh: 'YZN-063、HSM-419 已按「4K + 中文字幕」优选策略匹配到 2 个高做种种子。',
        contentEn: 'YZN-063 and HSM-419 matched 2 well-seeded releases via your selection policy.',
        isRead: false,
        createdAt: '2026-12-14T08:20:00Z',
      ),
      DemoNotificationRecord(
        id: 3,
        category: 'system',
        titleZh: '欢迎体验 SakuraMedia 在线 Demo',
        titleEn: 'Welcome to SakuraMedia Live Demo',
        contentZh: '当前为纯前端内存演示环境，所有增删改操作实时生效，刷新页面或点击右下角「重置数据」即可还原。',
        contentEn: 'This is a zero-backend in-memory demo. All edits work live and reset on refresh or via the Reset button.',
        isRead: true,
        createdAt: '2026-12-13T18:00:00Z',
      ),
    ];

    configValues = <String, dynamic>{
      'optional_services': <String, dynamic>{
        'qdrant_enabled': true,
        'image_search_enabled': true,
        'qdrant_url': 'http://qdrant:6333',
        'qdrant_api_key': '',
        'inference_url': 'http://joytag:8001',
        'inference_api_key': '',
      },
      'media': <String, dynamic>{'allowed_min_video_file_size': 104857600},
      'scheduler': <String, dynamic>{
        'actor_subscription_sync_cron': '0 4 * * *',
        'subscribed_movie_auto_download_cron': '*/30 * * * *',
        'download_task_sync_cron': '*/5 * * * *',
        'download_task_auto_import_cron': '*/10 * * * *',
        'movie_stats_sync_cron': '30 3 * * *',
        'media_file_hash_backfill_cron': '0 2 * * 0',
        'media_file_scan_cron': '0 */6 * * *',
        'media_thumbnail_cron': '*/15 * * * *',
        'image_search_index_cron': '*/20 * * * *',
        'movie_similarity_recompute_cron': '0 5 * * *',
        'moment_recommendation_generate_cron': '30 5 * * *',
        'daily_recommendation_generate_cron': '0 6 * * *',
        'activity_cleanup_cron': '0 1 * * *',
        'gfriends_filetree_refresh_cron': '0 3 * * 1',
        'strm_export_sync_cron': '0 */4 * * *',
        'movie_summary_backfill_cron': '',
        'movie_translation_cron': '',
        'worker_default_concurrency': 4,
      },
      'logging': <String, dynamic>{'level': 'INFO'},
    };

    strmSettings = <String, dynamic>{
      'enabled': true,
      'export_root_path': '/data/strm',
      'base_url': 'https://media.demo.local',
      'library_ids': <int>[1, 2],
      'export_extrafanart': true,
      'secret_rotated_at': '2026-11-01T00:00:00Z',
      'cron_expr': '0 */4 * * *',
      'last_task_run': null,
    };

    movieTranslationSettings = <String, dynamic>{
      'enabled': false,
      'has_api_key': false,
      'base_url': 'https://api.deepseek.com',
      'model': 'deepseek-chat',
      'api_type': 'chat_completions',
      'reasoning_effort': 'none',
      'timeout_seconds': 60.0,
      'min_release_year': 2015,
      'target_language': 'zh-CN',
      'updated_at': null,
    };

    apiKeys = <Map<String, dynamic>>[
      <String, dynamic>{
        'id': 1,
        'name': 'Demo MCP Agent',
        'key_hint': 'sk_demo_****9f2a',
        'created_at': '2026-12-01T10:00:00Z',
        'last_used_at': '2026-12-14T08:50:00Z',
        'recoverable': true,
      },
    ];
  }

  static int thumbnailIdFor(int mediaId, int offsetIndex) =>
      mediaId * 1000 + offsetIndex + 1;

  DemoMovieRecord? findMovie(String movieNumber) {
    final normalized = movieNumber.trim().toUpperCase();
    for (final movie in movies) {
      if (movie.movieNumber.toUpperCase() == normalized) {
        return movie;
      }
    }
    return null;
  }

  DemoMovieRecord? findMovieByMediaId(int mediaId) {
    for (final movie in movies) {
      if (movie.mediaId == mediaId) return movie;
    }
    return null;
  }

  DemoVideoItemRecord? findVideoByMediaId(int mediaId) {
    for (final video in videos) {
      if (video.mediaId == mediaId) return video;
    }
    return null;
  }

  DemoVideoSource? videoSourceForMediaId(int mediaId) {
    return findMovieByMediaId(mediaId)?.videoSource ??
        findVideoByMediaId(mediaId)?.videoSource;
  }

  DemoActorRecord? findActor(int actorId) {
    for (final actor in actors) {
      if (actor.id == actorId) return actor;
    }
    return null;
  }

  DemoPlaylistRecord? findPlaylist(int playlistId) {
    for (final playlist in playlists) {
      if (playlist.id == playlistId) return playlist;
    }
    return null;
  }

  double? averageScoreFor(String movieNumber) {
    final values = movieRatings[movieNumber];
    if (values == null || values.isEmpty) return null;
    final sum = values.values.fold<int>(0, (acc, v) => acc + v);
    return double.parse((sum / values.length).toStringAsFixed(1));
  }

  void touchRecentlyPlayed(String movieNumber) {
    final recent = findPlaylist(9);
    if (recent == null) return;
    recent.movieNumbers.remove(movieNumber);
    recent.movieNumbers.insert(0, movieNumber);
    recent.updatedAt = DateTime.now().toUtc().toIso8601String();
  }

  void recordView(String entityType, String targetId) {
    viewHistory.removeWhere(
      (entry) => entry.entityType == entityType && entry.targetId == targetId,
    );
    viewHistory.insert(0, (
      entityType: entityType,
      targetId: targetId,
      viewedAt: DateTime.now().toUtc().toIso8601String(),
    ));
    if (viewHistory.length > 20) {
      viewHistory.removeRange(20, viewHistory.length);
    }
  }
}
