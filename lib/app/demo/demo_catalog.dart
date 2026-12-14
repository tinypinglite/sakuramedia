// 在线交互式 Demo 的静态目录数据：外链公开 CC 视频源、影片/演员/标签双语元数据与演示候选源。
//
// 所有图片指向 `web/demo-assets/` 下的轻量 WebP 静态资源（由 GitHub Pages 同源下发），
// 所有可播视频直接加载公开 CC 协议远端 MP4（不入库）。

class DemoVideoSource {
  const DemoVideoSource({
    required this.slug,
    required this.playUrl,
    required this.durationSeconds,
    required this.width,
    required this.height,
    required this.frameRate,
    required this.bitRate,
    required this.fileSizeBytes,
    required this.thumbStepSeconds,
    required this.thumbCount,
    required this.licenseLabel,
  });

  final String slug;
  final String playUrl;
  final int durationSeconds;
  final int width;
  final int height;
  final double frameRate;
  final int bitRate;
  final int fileSizeBytes;
  final int thumbStepSeconds;
  final int thumbCount;
  final String licenseLabel;

  String get resolution => '${width}x$height';

  List<int> get thumbnailOffsets => List<int>.generate(
    thumbCount,
    (index) => (index + 1) * thumbStepSeconds,
  );

  String thumbnailPath(int offsetSeconds) =>
      '/demo-assets/thumbs/$slug/$offsetSeconds.webp';
}

const DemoVideoSource kDemoVideoTos = DemoVideoSource(
  slug: 'tos',
  playUrl: 'https://archive.org/download/Tears-of-Steel/tears_of_steel_720p.mp4',
  durationSeconds: 734,
  width: 862,
  height: 360,
  frameRate: 24.0,
  bitRate: 832000,
  fileSizeBytes: 76435802,
  thumbStepSeconds: 15,
  thumbCount: 48,
  licenseLabel: 'Tears of Steel (CC BY 3.0)',
);

const DemoVideoSource kDemoVideoBbb = DemoVideoSource(
  slug: 'bbb',
  playUrl:
      'https://archive.org/download/BigBuckBunny_124/Content/big_buck_bunny_720p_surround.mp4',
  durationSeconds: 596,
  width: 640,
  height: 360,
  frameRate: 24.0,
  bitRate: 830000,
  fileSizeBytes: 61878609,
  thumbStepSeconds: 15,
  thumbCount: 39,
  licenseLabel: 'Big Buck Bunny (CC BY 3.0)',
);

const DemoVideoSource kDemoVideoEd = DemoVideoSource(
  slug: 'ed',
  playUrl: 'https://archive.org/download/ElephantsDream/ed_1024_512kb.mp4',
  durationSeconds: 653,
  width: 426,
  height: 240,
  frameRate: 24.0,
  bitRate: 576000,
  fileSizeBytes: 47065346,
  thumbStepSeconds: 15,
  thumbCount: 43,
  licenseLabel: 'Elephants Dream (CC BY 2.5)',
);

const DemoVideoSource kDemoVideoSintel = DemoVideoSource(
  slug: 'sintel',
  playUrl:
      'https://download.blender.org/durian/trailer/sintel_trailer-720p.mp4',
  durationSeconds: 52,
  width: 1280,
  height: 720,
  frameRate: 24.0,
  bitRate: 1170000,
  fileSizeBytes: 7608204,
  thumbStepSeconds: 4,
  thumbCount: 12,
  licenseLabel: 'Sintel Trailer (CC BY 3.0)',
);

const List<DemoVideoSource> kDemoVideoSources = <DemoVideoSource>[
  kDemoVideoTos,
  kDemoVideoBbb,
  kDemoVideoEd,
  kDemoVideoSintel,
];

const List<String> kDemoMovieNumbers = <String>[
  'SKR-042',
  'LUM-108',
  'NRT-215',
  'KZE-019',
  'HBR-304',
  'MZK-088',
  'AOR-126',
  'SNK-401',
  'YKR-073',
  'TSB-512',
  'KMR-209',
  'FJK-318',
  'HNK-164',
  'RKM-095',
  'AZM-271',
  'SRN-382',
  'MNR-140',
  'KTG-256',
  'YZN-063',
  'HSM-419',
  'TKN-177',
  'NKM-325',
  'OGR-084',
  'WKB-291',
];

const List<String> kDemoMovieTitlesZh = <String>[
  '海街夏夜',
  '潮声与微光',
  '雨后东京塔',
  '午后咖啡馆',
  '山雾来信',
  '暮色海岸线',
  '星夜电车',
  '白昼之梦',
  '晴空下的风铃',
  '秋日回廊',
  '浅草黄昏',
  '月光泳池',
  '港湾微风',
  '樱花坡道',
  '旧城电影院',
  '雨季来访者',
  '冬日温泉宿',
  '夜航灯塔',
  '玻璃温室',
  '长夏未央',
  '森林木屋',
  '晨雾港口',
  '云端站台',
  '初雪约定',
];

const List<String> kDemoMovieTitlesEn = <String>[
  'Summer Night by the Sea',
  'Tide & Glimmer',
  'Tokyo After Rain',
  'Afternoon Café',
  'Letters in the Mist',
  'Twilight Coastline',
  'Starlight Tram',
  'Daydream',
  'Wind Chimes Under Clear Skies',
  'Autumn Corridor',
  'Asakusa at Dusk',
  'Moonlit Pool',
  'Harbor Breeze',
  'Sakura Slope',
  'Old Town Cinema',
  'Visitor in the Rainy Season',
  'Winter Onsen Inn',
  'Night Lighthouse',
  'Glass Conservatory',
  'Endless Summer',
  'Forest Cabin',
  'Misty Morning Port',
  'Cloud Station',
  'First Snow Promise',
];

const List<String> kDemoSummariesZh = <String>[
  '盛夏海滨小镇的夜色纪实，穿行于微风港湾、末班电车与柔和暮光之间。片源挂载 Tears of Steel 公开 CC 影像，支持点击右侧缩略图直达对应画面、按 B 收藏时刻、圈选切片。',
  '清晨林间微风与轻快光影的短片记录，挂载 Big Buck Bunny 公开 CC 影像，支持实时拖动、帧级定位与多版本切换演示。',
  '穿梭于机械回廊与雨后城景之间的超现实短片，挂载 Elephants Dream 公开 CC 影像，适合体验时间轴缩略图与时刻合集连播。',
  '720P 清晰画质的奇幻预告短片，加载轻快，挂载 Sintel Trailer 公开 CC 影像，适合快速测试移动端与桌面端播控体验。',
];

const List<String> kDemoSummariesEn = <String>[
  'An atmospheric summer night along the coast. Backed by the open-license Tears of Steel CC film—click any right-hand thumbnail to seek to that exact frame, press B to bookmark a Moment, or select a range to create a Clip.',
  'Crisp woodland sunlight and playful motion. Backed by the open-license Big Buck Bunny CC film for instant seeking, thumbnail scrubbing, and Moment bookmarking.',
  'Surreal architecture and moody city lighting. Backed by the open-license Elephants Dream CC film—great for testing timeline thumbnails and Moment collections.',
  'Fast-loading 720p fantasy preview backed by the open-license Sintel Trailer CC clip for quick desktop and mobile playback testing.',
];

class DemoActorSeed {
  const DemoActorSeed({
    required this.id,
    required this.nameZh,
    required this.nameEn,
    required this.aliasZh,
    required this.aliasEn,
    required this.avatarIndex,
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
    required this.initialSubscribed,
  });

  final int id;
  final String nameZh;
  final String nameEn;
  final String aliasZh;
  final String aliasEn;
  final int avatarIndex;
  final int age;
  final String birthday;
  final int heightCm;
  final int bustCm;
  final int waistCm;
  final int hipsCm;
  final String cup;
  final String birthplaceZh;
  final String birthplaceEn;
  final String bloodType;
  final bool initialSubscribed;

  String avatarPath() =>
      '/demo-assets/avatars/avatar-${avatarIndex.toString().padLeft(2, '0')}.webp';
}

const List<DemoActorSeed> kDemoActorSeeds = <DemoActorSeed>[
  DemoActorSeed(
    id: 91,
    nameZh: '浅川遥',
    nameEn: 'Haruka Asakawa',
    aliasZh: '浅川遥 / Haruka',
    aliasEn: 'Haruka Asakawa / Haruka',
    avatarIndex: 0,
    age: 24,
    birthday: '2002-04-12',
    heightCm: 164,
    bustCm: 86,
    waistCm: 58,
    hipsCm: 88,
    cup: 'D',
    birthplaceZh: '神奈川县',
    birthplaceEn: 'Kanagawa',
    bloodType: 'A',
    initialSubscribed: true,
  ),
  DemoActorSeed(
    id: 92,
    nameZh: '白石晴',
    nameEn: 'Haru Shiraishi',
    aliasZh: '白石晴 / Shiraishi',
    aliasEn: 'Haru Shiraishi',
    avatarIndex: 1,
    age: 23,
    birthday: '2003-07-22',
    heightCm: 161,
    bustCm: 84,
    waistCm: 57,
    hipsCm: 86,
    cup: 'C',
    birthplaceZh: '东京都',
    birthplaceEn: 'Tokyo',
    bloodType: 'O',
    initialSubscribed: false,
  ),
  DemoActorSeed(
    id: 93,
    nameZh: '星野凛',
    nameEn: 'Rin Hoshino',
    aliasZh: '星野凛 / Rin',
    aliasEn: 'Rin Hoshino',
    avatarIndex: 2,
    age: 26,
    birthday: '2000-11-05',
    heightCm: 167,
    bustCm: 88,
    waistCm: 59,
    hipsCm: 89,
    cup: 'E',
    birthplaceZh: '大阪府',
    birthplaceEn: 'Osaka',
    bloodType: 'B',
    initialSubscribed: true,
  ),
  DemoActorSeed(
    id: 94,
    nameZh: '藤原葵',
    nameEn: 'Aoi Fujiwara',
    aliasZh: '藤原葵 / Aoi',
    aliasEn: 'Aoi Fujiwara',
    avatarIndex: 3,
    age: 25,
    birthday: '2001-02-19',
    heightCm: 159,
    bustCm: 83,
    waistCm: 56,
    hipsCm: 85,
    cup: 'C',
    birthplaceZh: '京都府',
    birthplaceEn: 'Kyoto',
    bloodType: 'AB',
    initialSubscribed: true,
  ),
  DemoActorSeed(
    id: 95,
    nameZh: '神谷澪',
    nameEn: 'Mio Kamiya',
    aliasZh: '神谷澪 / Mio',
    aliasEn: 'Mio Kamiya',
    avatarIndex: 4,
    age: 22,
    birthday: '2004-09-14',
    heightCm: 163,
    bustCm: 85,
    waistCm: 58,
    hipsCm: 87,
    cup: 'D',
    birthplaceZh: '福冈县',
    birthplaceEn: 'Fukuoka',
    bloodType: 'A',
    initialSubscribed: false,
  ),
  DemoActorSeed(
    id: 96,
    nameZh: '高桥菜月',
    nameEn: 'Natsuki Takahashi',
    aliasZh: '高桥菜月 / Natsuki',
    aliasEn: 'Natsuki Takahashi',
    avatarIndex: 5,
    age: 27,
    birthday: '1999-06-30',
    heightCm: 166,
    bustCm: 89,
    waistCm: 60,
    hipsCm: 90,
    cup: 'E',
    birthplaceZh: '北海道',
    birthplaceEn: 'Hokkaido',
    bloodType: 'O',
    initialSubscribed: true,
  ),
];

class DemoTagSeed {
  const DemoTagSeed({
    required this.id,
    required this.nameZh,
    required this.nameEn,
  });

  final int id;
  final String nameZh;
  final String nameEn;
}

const List<DemoTagSeed> kDemoTagSeeds = <DemoTagSeed>[
  DemoTagSeed(id: 4, nameZh: '海滨外景', nameEn: 'Coastal'),
  DemoTagSeed(id: 5, nameZh: '4K 修复', nameEn: '4K Remaster'),
  DemoTagSeed(id: 6, nameZh: '剧情向', nameEn: 'Drama'),
  DemoTagSeed(id: 7, nameZh: '氛围感', nameEn: 'Atmospheric'),
  DemoTagSeed(id: 8, nameZh: '中文字幕', nameEn: 'Subtitled'),
  DemoTagSeed(id: 9, nameZh: '城市夜景', nameEn: 'City Night'),
  DemoTagSeed(id: 10, nameZh: '旅行纪实', nameEn: 'Travelogue'),
  DemoTagSeed(id: 11, nameZh: '单人主演', nameEn: 'Solo Lead'),
];

const List<(String zh, String en)> kDemoSeriesNames = <(String, String)>[
  ('海街纪事', 'Coastal Nights'),
  ('都市光影集', 'City Lights'),
  ('四季旅途', 'Four Seasons'),
  ('午夜映象', 'Midnight Cinema'),
];

const List<(String zh, String en)> kDemoMakerNames = <(String, String)>[
  ('光影映像', 'Lumina Studio'),
  ('樱风映画', 'Sakura Pictures'),
  ('星夜工坊', 'Starlight Works'),
  ('潮汐纪实', 'Tide Films'),
];

const List<(String zh, String en)> kDemoDirectorNames = <(String, String)>[
  ('佐藤健二', 'Kenji Sato'),
  ('林明宏', 'Akihiro Hayashi'),
  ('高木由美', 'Yumi Takagi'),
  ('中村拓真', 'Takuma Nakamura'),
];

/// 下载选源策略演练用的模拟候选源（支持按规则实时筛选与排序）。
class DemoDownloadCandidateSeed {
  const DemoDownloadCandidateSeed({
    required this.sourceUri,
    required this.indexerName,
    required this.indexerKind,
    required this.titleSuffix,
    required this.description,
    required this.sizeBytes,
    required this.seeders,
    required this.ageDays,
  });

  final String sourceUri;
  final String indexerName;
  final String indexerKind;
  final String titleSuffix;
  final String description;
  final int sizeBytes;
  final int seeders;
  final int ageDays;
}

const List<DemoDownloadCandidateSeed> kDemoDownloadCandidateSeeds =
    <DemoDownloadCandidateSeed>[
      DemoDownloadCandidateSeed(
        sourceUri: 'magnet:?xt=urn:btih:demo014ksub8888888888888888888888888881',
        indexerName: 'M-Team PT',
        indexerKind: 'pt',
        titleSuffix: '4K.2160p.WEB-DL.H265.中字-C',
        description: '4K HEVC 中文字幕 官方精选高码率版本',
        sizeBytes: 11811160064, // 11.0 GB
        seeders: 68,
        ageDays: 2,
      ),
      DemoDownloadCandidateSeed(
        sourceUri: 'magnet:?xt=urn:btih:demo021080c888888888888888888888888882',
        indexerName: 'M-Team PT',
        indexerKind: 'pt',
        titleSuffix: '1080p.BluRay.x264.中文字幕-C',
        description: '1080p 蓝光压制 含外挂中文简繁字幕',
        sizeBytes: 5905580032, // 5.5 GB
        seeders: 42,
        ageDays: 5,
      ),
      DemoDownloadCandidateSeed(
        sourceUri: 'magnet:?xt=urn:btih:demo03uncens88888888888888888888888883',
        indexerName: 'Sukebei BT',
        indexerKind: 'bt',
        titleSuffix: '1080p.Uncensored.Leaked.UC',
        description: 'Uncensored leaked release with Chinese subtitle',
        sizeBytes: 7516192768, // 7.0 GB
        seeders: 25,
        ageDays: 9,
      ),
      DemoDownloadCandidateSeed(
        sourceUri: 'magnet:?xt=urn:btih:demo04vr8k8888888888888888888888888884',
        indexerName: 'Sukebei BT',
        indexerKind: 'bt',
        titleSuffix: '8K.VR.SBS.HEVC',
        description: 'VR side-by-side release',
        sizeBytes: 24696061952, // 23.0 GB
        seeders: 12,
        ageDays: 14,
      ),
      DemoDownloadCandidateSeed(
        sourceUri: 'magnet:?xt=urn:btih:demo05small888888888888888888888888885',
        indexerName: 'Nyaa BT',
        indexerKind: 'bt',
        titleSuffix: '480p.SD.Rip',
        description: 'Low bitrate SD rip',
        sizeBytes: 629145600, // 600 MB
        seeders: 9,
        ageDays: 30,
      ),
      DemoDownloadCandidateSeed(
        sourceUri: 'magnet:?xt=urn:btih:demo06dead8888888888888888888888888886',
        indexerName: 'Nyaa BT',
        indexerKind: 'bt',
        titleSuffix: '1080p.RAW.NoSub',
        description: 'No active seeders',
        sizeBytes: 4831838208, // 4.5 GB
        seeders: 0,
        ageDays: 90,
      ),
    ];

String demoPosterPath(int index) =>
    '/demo-assets/posters/poster-${(index % 24).toString().padLeft(2, '0')}.webp';

String demoFramePath(int index) =>
    '/demo-assets/frames/frame-${(index % 25).toString().padLeft(2, '0')}.webp';

const String kDemoHeroFramePath = '/demo-assets/frames/frame-90.webp';
