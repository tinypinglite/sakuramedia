import 'package:material_ui/material_ui.dart';

/// 跨平台组件尺寸令牌：区分桌面（[defaults]）与移动（[mobile]）两套预设。
@immutable
class AppComponentTokens extends ThemeExtension<AppComponentTokens> {
  /// 全站卡片网格统一规格：按卡片朝向区分的三档目标列宽与列数上限。
  ///
  /// 卡片列表页、合集列表和合集详情都从这里取值（桌面/移动两套构造器共用）。
  /// 调整卡片密度时只改这三个目标列宽常量，界面其余部分不需要再动。
  static const double defaultCardGridPortraitTargetWidth = 180;
  static const double defaultCardGridMixedTargetWidth = 240;
  static const double defaultCardGridLandscapeTargetWidth = 240;
  static const int defaultCardGridMaxColumns = 8;

  const AppComponentTokens._({
    this.buttonHeightMd = 36,
    this.buttonHeightSm = 32,
    this.buttonHeightXs = 28,
    this.buttonHeight2xs = 24,
    this.buttonHorizontalPaddingMd = 14,
    this.buttonHorizontalPaddingSm = 10,
    this.buttonHorizontalPaddingXs = 8,
    this.buttonHorizontalPadding2xs = 6,
    this.switchTrackWidth = 36,
    this.switchTrackHeight = 20,
    this.switchThumbDiameter = 16,
    this.downloadTaskCoverWidth = 220,
    this.importMetadataCandidateCoverWidth = 160,
    this.importMetadataCandidateCoverHeight = 90,
    this.listRowCoverWidth = 234,
    this.listGroupHeaderCoverWidth = 120,
    this.listGroupHeaderCoverHeight = 68,
    this.movieDetailPillHorizontalPadding = 8,
    this.movieDetailPillVerticalPadding = 4,
    this.playlistBannerHeight = 100,
    this.mobileBottomNavHeight = 52,
    this.mobileLatestMovieCardWidth = 142,
  });

  const AppComponentTokens.defaults() : this._();

  const AppComponentTokens.mobile()
    : this._(
        buttonHeightMd: 40,
        buttonHeightSm: 36,
        buttonHeightXs: 32,
        buttonHeight2xs: 28,
        buttonHorizontalPaddingMd: 16,
        buttonHorizontalPaddingSm: 12,
        buttonHorizontalPaddingXs: 10,
        buttonHorizontalPadding2xs: 8,
        switchTrackWidth: 44,
        switchTrackHeight: 24,
        switchThumbDiameter: 18,
        downloadTaskCoverWidth: 96,
        importMetadataCandidateCoverWidth: 128,
        importMetadataCandidateCoverHeight: 72,
        listRowCoverWidth: 92,
        listGroupHeaderCoverWidth: 96,
        listGroupHeaderCoverHeight: 54,
        movieDetailPillHorizontalPadding: 9,
        movieDetailPillVerticalPadding: 5,
        playlistBannerHeight: 104,
        mobileBottomNavHeight: 56,
        mobileLatestMovieCardWidth: 148,
      );

  // 桌面与移动共享的固定尺寸

  final double desktopTitleBarHeight = 56;

  /// macOS 红绿灯区宽度：原生侧 close 中心对齐侧栏菜单图标（29pt）后，
  /// zoom 右缘约在 76pt；收起/展开按钮与收起态顶栏留白从此处起算。
  final double desktopMacTrafficLightInsetWidth = 76;
  final double desktopTitleBarControlGap = 8;
  final double movieCardTargetWidth = 220;
  final double movieThumbnailTargetWidth = 128;
  final double movieCardAspectRatio = 0.7;

  /// 卡片网格（列表页 / 合集列表 / 合集详情）统一目标列宽，按卡片朝向分档。
  ///
  /// - [cardGridPortraitTargetWidth]：整页竖图卡片（影片海报、女优等）。
  /// - [cardGridMixedTargetWidth]：横竖混排、布局前无法判定朝向的网格。
  /// - [cardGridLandscapeTargetWidth]：整页横图卡片（16:9 切片 / 时刻 / 图搜等）。
  final double cardGridPortraitTargetWidth = defaultCardGridPortraitTargetWidth;
  final double cardGridMixedTargetWidth = defaultCardGridMixedTargetWidth;
  final double cardGridLandscapeTargetWidth =
      defaultCardGridLandscapeTargetWidth;

  /// 卡片网格统一列数上限。
  final int cardGridMaxColumns = defaultCardGridMaxColumns;

  final double iconSizeXs = 16;
  final double iconSize2xs = 14;
  final double iconSize3xs = 12;
  final double iconSizeSm = 18;
  final double iconSizeMd = 20;
  final double iconSizeLg = 22;
  final double iconSizeXl = 24;
  final double iconSize2xl = 32;
  final double iconSize3xl = 36;
  final double iconSize4xl = 44;

  final double buttonHeightLg = 48;
  final double buttonGapMd = 8;
  final double buttonGapSm = 6;
  final double buttonGapXs = 4;
  final double buttonGap2xs = 4;

  final double movieCardLoaderSize = 18;
  final double movieCardLoaderStrokeWidth = 2;
  final double movieCardStatusBadgeSize = 24;

  /// 影片卡顶部烟熏胶囊高度（左上媒体/已看胶囊与右上热度胶囊等高对齐）。
  final double movieCardOverlayPillHeight = 20;

  /// 影片卡右下角订阅圆形按钮视觉直径（与悬停动作按钮同档，点击热区外扩至 [subscriptionHeartHitSize]）。
  final double movieCardSubscribeButtonSize = 28;

  /// 封面底部观看进度条高度。
  final double coverProgressBarHeight = 6;

  /// 订阅心形等小图标的命中区尺寸：视觉图标保持 24/28，外层点击区扩大到该值。
  final double subscriptionHeartHitSize = 44;
  final double downloadTaskCardMinHeight = 120;
  final double downloadTaskProgressHeight = 6;
  final double listRowCoverHeight = 132;

  final double movieDetailPlotThumbnailWidth = 132;
  final double movieDetailPlotThumbnailHeight = 88;
  final double movieDetailActorAvatarSize = 58;
  final double movieDetailActorCardWidth = 84;
  final double movieDetailSectionGap = 16;
  final double movieDetailSectionTitleGap = 8;
  final double movieDetailPillGap = 6;
  final double movieDetailDialogWidth = 960;
  final double movieDetailDialogMinHeight = 560;
  final double movieDetailPlotPreviewMaxWidth = 980;
  final double movieDetailPlotPreviewMaxHeight = 720;
  final double movieDetailPlotPreviewThumbnailWidth = 112;
  final double movieDetailPlotPreviewThumbnailHeight = 72;
  final double playlistDialogWidth = 520;
  final double clipPlayerDialogWidth = 880;
  final double mobileTopTabHeight = 44;

  /// 顶栏筛选入口里筛选摘要的最大宽度，超出省略号，避免挤掉右侧信息/操作。
  final double mobileFilterEntryMaxLabelWidth = 140;
  final double mobileSubpageLeadingWidth = 60;
  final double moviePlayerThumbnailAspectRatio = 16 / 9;

  // 桌面与移动分档尺寸（共 22 项）

  final double buttonHeightMd;
  final double buttonHeightSm;
  final double buttonHeightXs;
  final double buttonHeight2xs;
  final double buttonHorizontalPaddingMd;
  final double buttonHorizontalPaddingSm;
  final double buttonHorizontalPaddingXs;
  final double buttonHorizontalPadding2xs;

  /// 紧凑启停开关（[AppSwitch]）的轨道宽 / 轨道高 / 拇指直径。
  final double switchTrackWidth;
  final double switchTrackHeight;
  final double switchThumbDiameter;

  final double downloadTaskCoverWidth;

  /// 导入失败项「手动匹配」候选行的 16:9 宽图封面尺寸。
  final double importMetadataCandidateCoverWidth;
  final double importMetadataCandidateCoverHeight;

  /// 列表行卡（媒体管理 / 订阅管理）左侧封面宽度（桌面 16:9 宽图、移动窄竖图）。
  /// 封面贴左整高、由行卡圆角裁剪。
  final double listRowCoverWidth;

  /// 分组卡组头的小缩略图尺寸（桌面 / 移动分档），与行卡封面区分层级。
  final double listGroupHeaderCoverWidth;
  final double listGroupHeaderCoverHeight;

  final double movieDetailPillHorizontalPadding;
  final double movieDetailPillVerticalPadding;
  final double playlistBannerHeight;
  final double mobileBottomNavHeight;
  final double mobileLatestMovieCardWidth;

  /// 由桌面/移动预设构造，不提供逐字段运行期覆写。
  @override
  AppComponentTokens copyWith() => this;

  @override
  AppComponentTokens lerp(ThemeExtension<AppComponentTokens>? other, double t) {
    if (other is! AppComponentTokens || identical(this, other)) {
      return this;
    }
    return t < 0.5 ? this : other;
  }
}

extension AppComponentTokensThemeDataX on ThemeData {
  AppComponentTokens get appComponentTokens =>
      extension<AppComponentTokens>() ?? const AppComponentTokens.defaults();
}

extension AppComponentTokensBuildContextX on BuildContext {
  AppComponentTokens get appComponentTokens =>
      Theme.of(this).appComponentTokens;
}
