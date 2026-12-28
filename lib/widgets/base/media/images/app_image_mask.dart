import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/config/app_image_config.dart';
import 'package:sakuramedia/core/media/app_image_provider.dart';
import 'package:sakuramedia/theme.dart';

/// 开发期图片遮罩。
///
/// `ENABLE_BLUR=true` 时所有图片入口都应在解析远端 [ImageProvider] 之前短路：
/// 若本机 `assets/blur_placeholders/` 目录存在本地风景图（由 `.gitignore` 忽略、
/// 不入库），按启动时随机打乱后的映射替换显示；目录无图时回退到由 URL / 字节内容
/// 稳定派生的纯色块，既避免意外展示，也不产生远端图片请求。
abstract final class AppImageMask {
  static const String placeholderAssetPrefix = 'assets/blur_placeholders/';
  static const Set<String> _supportedImageExtensions = <String>{
    '.jpg',
    '.jpeg',
    '.png',
    '.webp',
  };

  static List<String> _assetPaths = const <String>[];
  static bool _initialized = false;

  static bool get enabled => AppImageConfig.enableBlur;

  static bool get hasImages => _assetPaths.isNotEmpty;

  /// 启动时扫描 `assets/blur_placeholders/` 下的本地风景图并随机打乱。
  ///
  /// 目录无图片或测试环境缺失清单时列表为空，自动回退纯色遮罩。
  static Future<void> ensureInitialized({
    AssetBundle? bundle,
    math.Random? random,
  }) async {
    if (_initialized) {
      return;
    }
    _initialized = true;
    try {
      final manifest = await AssetManifest.loadFromAssetBundle(
        bundle ?? rootBundle,
      );
      final paths =
          manifest.listAssets().where(_isPlaceholderImageAsset).toList()
            ..sort();
      paths.shuffle(random ?? math.Random());
      _assetPaths = paths;
    } on Object catch (_) {
      // 清单缺失或受限测试环境下降级为纯色遮罩，不阻塞应用启动。
      _assetPaths = const <String>[];
    }
  }

  /// 按 seed 选出本会话随机映射的本地风景图路径；无图或空 seed 返回 null。
  static String? assetPathFor(String seed) {
    final normalizedSeed = seed.trim();
    if (normalizedSeed.isEmpty || _assetPaths.isEmpty) {
      return null;
    }
    final index = _distributedHash(normalizedSeed) % _assetPaths.length;
    return _assetPaths[index];
  }

  /// 按 seed 返回本地风景图 [ImageProvider]；无图或空 seed 返回 null。
  static ImageProvider<Object>? imageProviderFor(String seed) {
    final path = assetPathFor(seed);
    if (path == null) {
      return null;
    }
    return AssetImage(path);
  }

  /// 渲染遮罩占位：本地风景图可用时显示随机风景图，否则回退纯色块。
  static Widget buildMask(
    BuildContext context, {
    required String seed,
    BoxFit fit = BoxFit.cover,
    AlignmentGeometry alignment = Alignment.center,
    int? cacheWidth,
    int? cacheHeight,
  }) {
    final provider = imageProviderFor(seed);
    final fallbackColor = colorFor(context, seed);
    if (provider == null) {
      return ColoredBox(color: fallbackColor);
    }
    final resolvedProvider = cacheWidth != null || cacheHeight != null
        ? ResizeImage(
            provider,
            width: cacheWidth,
            height: cacheHeight,
            allowUpscaling: false,
          )
        : provider;
    return Image(
      image: resolvedProvider,
      fit: fit,
      alignment: alignment,
      errorBuilder: (context, error, stackTrace) =>
          ColoredBox(color: fallbackColor),
    );
  }

  @visibleForTesting
  static void debugReset({List<String> assetPaths = const <String>[]}) {
    _initialized = assetPaths.isNotEmpty;
    _assetPaths = List<String>.of(assetPaths);
  }

  /// 同一 seed 始终得到同一颜色；空 seed 回退主题占位色。
  static Color colorFor(BuildContext context, String seed) {
    final base = context.appColors.surfaceMuted;
    final normalizedSeed = seed.trim();
    if (normalizedSeed.isEmpty) {
      return base;
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hue = (_stableHash(normalizedSeed) % 360).toDouble();
    final tint = HSLColor.fromAHSL(
      1,
      hue,
      0.38,
      isDark ? 0.32 : 0.84,
    ).toColor();
    return Color.alphaBlend(tint.withValues(alpha: isDark ? 0.55 : 0.45), base);
  }

  /// 去掉签名参数后的 URL，保证签名轮换时同一张图映射稳定。
  static String seedForUrl(String rawUrl) {
    final normalizedUrl = rawUrl.trim();
    if (normalizedUrl.isEmpty) {
      return '';
    }
    return stableImageCacheKey(normalizedUrl);
  }

  /// 本地选择/上传图片用内容派生 seed，避免同一文件重建时漂移。
  static String seedForBytes(Uint8List bytes) {
    var hash = 0x811c9dc5;
    hash = _mix(hash, bytes.length);
    final limit = bytes.length < 64 ? bytes.length : 64;
    for (var index = 0; index < limit; index++) {
      hash = _mix(hash, bytes[index]);
    }
    return 'bytes:$hash';
  }

  static String seedForProvider(ImageProvider<Object>? provider) {
    if (provider is MemoryImage) {
      return seedForBytes(provider.bytes);
    }
    if (provider is FileImage) {
      return provider.file.path;
    }
    if (provider is AssetImage) {
      return provider.assetName;
    }
    if (provider is NetworkImage) {
      return seedForUrl(provider.url);
    }
    if (provider is ResizeImage) {
      return seedForProvider(provider.imageProvider);
    }
    return provider?.toString() ?? '';
  }

  static bool _isPlaceholderImageAsset(String path) {
    if (!path.startsWith(placeholderAssetPrefix)) {
      return false;
    }
    final fileName = path.substring(placeholderAssetPrefix.length);
    if (fileName.isEmpty ||
        fileName.startsWith('.') ||
        fileName.contains('/')) {
      return false;
    }
    final dotIndex = fileName.lastIndexOf('.');
    if (dotIndex <= 0) {
      return false;
    }
    final extension = fileName.substring(dotIndex).toLowerCase();
    return _supportedImageExtensions.contains(extension);
  }

  static int _distributedHash(String value) {
    var hash = _mix(_stableHash(value), value.length);
    hash ^= hash >> 16;
    return hash & 0xFFFFFFFF;
  }

  static int _stableHash(String value) {
    var hash = 0x811c9dc5;
    for (final codeUnit in value.codeUnits) {
      hash = _mix(hash, codeUnit);
    }
    return hash;
  }

  static int _mix(int hash, int value) {
    final next = (hash ^ value) * 0x01000193;
    return next & 0xFFFFFFFF;
  }
}
