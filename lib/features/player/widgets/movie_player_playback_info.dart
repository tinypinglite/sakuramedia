import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart';
import 'package:sakuramedia/core/format/app_number_format.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_icon_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';

const double _kLabelColumnWidth = 88;
const Set<String> _kHttpFileFormats = <String>{
  'mov',
  'mp4',
  'matroska',
  'mkv',
  'webm',
  'avi',
  'mpegts',
  'mpeg',
  'flv',
  'asf',
  'ogg',
};

enum MoviePlayerInterleaveMode { normal, splitAudio, audioDisabled }

@immutable
class MoviePlayerMediaInfo {
  const MoviePlayerMediaInfo({
    this.movieNumber,
    required this.sourceLabel,
    required this.libraryLabel,
    required this.fileSizeLabel,
    required this.durationLabel,
    required this.resolutionLabel,
  });

  final String? movieNumber;
  final String sourceLabel;
  final String libraryLabel;
  final String fileSizeLabel;
  final String durationLabel;
  final String resolutionLabel;
}

typedef MoviePlayerPlaybackInfoSnapshot = ({
  String decodingModeLabel,
  String videoCodecLabel,
  String videoDecoderLabel,
  String videoResolutionLabel,
  String mediaFrameRateLabel,
  String filterChainFrameRateLabel,
  String actualOutputFrameRateLabel,
  String videoBitrateLabel,
  String renderDropFrameLabel,
  String decoderDropFrameLabel,
  String delayedFrameLabel,
  String mistimedFrameLabel,
  String videoPixelFormatLabel,
  String audioCodecLabel,
  String audioChannelsLabel,
  String audioSampleRateLabel,
  String audioBitrateLabel,
  String dynamicRangeLabel,
  String dynamicRangeDetailLabel,
  String? playbackGatewayHostLabel,
  String? playbackGatewayRequestPathLabel,
  String? playbackModeLabel,
  String playbackDemuxerFormatLabel,
  String? playbackStreamTypeLabel,
  String? playbackSourceBufferLabel,
  String? playbackSourceDownloadRateLabel,
  String? interleaveStatusLabel,
  String? interleaveDetailLabel,
});

const MoviePlayerPlaybackInfoSnapshot moviePlayerPlaybackInfoSnapshotEmpty = (
  decodingModeLabel: '--',
  videoCodecLabel: '--',
  videoDecoderLabel: '--',
  videoResolutionLabel: '--',
  mediaFrameRateLabel: '--',
  filterChainFrameRateLabel: '--',
  actualOutputFrameRateLabel: '--',
  videoBitrateLabel: '--',
  renderDropFrameLabel: '--',
  decoderDropFrameLabel: '--',
  delayedFrameLabel: '--',
  mistimedFrameLabel: '--',
  videoPixelFormatLabel: '--',
  audioCodecLabel: '--',
  audioChannelsLabel: '--',
  audioSampleRateLabel: '--',
  audioBitrateLabel: '--',
  dynamicRangeLabel: '--',
  dynamicRangeDetailLabel: '--',
  playbackGatewayHostLabel: null,
  playbackGatewayRequestPathLabel: null,
  playbackModeLabel: null,
  playbackDemuxerFormatLabel: '--',
  playbackStreamTypeLabel: null,
  playbackSourceBufferLabel: null,
  playbackSourceDownloadRateLabel: null,
  interleaveStatusLabel: null,
  interleaveDetailLabel: null,
);

MoviePlayerPlaybackInfoSnapshot buildMoviePlayerPlaybackInfoSnapshot({
  required Track track,
  required VideoParams videoParams,
  required AudioParams audioParams,
  required double? audioBitrate,
  required double? videoBitrate,
  required double? estimatedVfFps,
  required String? hwdecCurrent,
  required double? renderDropFrameCount,
  required double? decoderDropFrameCount,
  required double? delayedFrameCount,
  required double? mistimedFrameCount,
  required double? renderDropFramePerSecond,
  required double? decoderDropFramePerSecond,
  required double? delayedFramePerSecond,
  required double? mistimedFramePerSecond,
  required AppLocalizations l10n,
  String? originalUrl,
  String? playbackModeLabel,
  String? fileFormat,
  double? bufferCacheDurationSeconds,
  int? bufferForwardBytes,
  double? downloadRateBytesPerSecond,
  String? interleaveStatusLabel,
  String? interleaveDetailLabel,
  MoviePlayerInterleaveMode interleaveMode = MoviePlayerInterleaveMode.normal,
}) {
  final rawUrl = _trimmedNonEmpty(originalUrl);
  final parsedUri = rawUrl == null ? null : Uri.tryParse(rawUrl);
  final mediaFrameRate = track.video.fps;
  final actualOutputFrameRate = calculateMoviePlayerActualOutputFpsEstimate(
    targetFps: estimatedVfFps ?? mediaFrameRate,
    renderDropPerSecond: renderDropFramePerSecond,
    decoderDropPerSecond: decoderDropFramePerSecond,
  );
  final effectiveInterleaveStatusLabel =
      interleaveMode == MoviePlayerInterleaveMode.splitAudio
      ? l10n.widgetMoviePlayerInterleaveSplitActiveTag
      : interleaveStatusLabel;

  return (
    decodingModeLabel: _buildDecodingModeLabel(
      hwdecCurrent: hwdecCurrent,
      hwPixelformat: videoParams.hwPixelformat,
      l10n: l10n,
    ),
    videoCodecLabel: _trimmedNonEmpty(track.video.codec) ?? '--',
    videoDecoderLabel: _trimmedNonEmpty(track.video.decoder) ?? '--',
    videoResolutionLabel: _buildResolutionLabel(
      width: videoParams.dw ?? track.video.w,
      height: videoParams.dh ?? track.video.h,
    ),
    mediaFrameRateLabel: _formatFpsLabel(mediaFrameRate),
    filterChainFrameRateLabel: _formatFpsLabel(estimatedVfFps),
    actualOutputFrameRateLabel: _formatFpsLabel(actualOutputFrameRate),
    videoBitrateLabel: _formatBitrateLabel(
      videoBitrate ?? track.video.bitrate?.toDouble(),
    ),
    renderDropFrameLabel: _formatCounterWithRateLabel(
      count: renderDropFrameCount,
      perSecond: renderDropFramePerSecond,
      l10n: l10n,
    ),
    decoderDropFrameLabel: _formatCounterWithRateLabel(
      count: decoderDropFrameCount,
      perSecond: decoderDropFramePerSecond,
      l10n: l10n,
    ),
    delayedFrameLabel: _formatCounterWithRateLabel(
      count: delayedFrameCount,
      perSecond: delayedFramePerSecond,
      l10n: l10n,
    ),
    mistimedFrameLabel: _formatCounterWithRateLabel(
      count: mistimedFrameCount,
      perSecond: mistimedFramePerSecond,
      l10n: l10n,
    ),
    videoPixelFormatLabel: _buildPixelFormatLabel(videoParams),
    audioCodecLabel: interleaveMode == MoviePlayerInterleaveMode.audioDisabled
        ? l10n.widgetMoviePlayerInterleaveAudioDisabledTag
        : _trimmedNonEmpty(track.audio.codec) ?? '--',
    audioChannelsLabel: _buildAudioChannelsLabel(
      audioParams.hrChannels ?? audioParams.channels ?? track.audio.channels,
      track.audio.audiochannels ?? audioParams.channelCount,
      l10n,
    ),
    audioSampleRateLabel: _formatSampleRateLabel(
      audioParams.sampleRate ?? track.audio.samplerate,
    ),
    audioBitrateLabel: _formatBitrateLabel(
      audioBitrate ?? track.audio.bitrate?.toDouble(),
    ),
    dynamicRangeLabel: _buildDynamicRangeLabel(videoParams, l10n),
    dynamicRangeDetailLabel: _buildDynamicRangeDetailLabel(videoParams, l10n),
    playbackGatewayHostLabel: _extractHost(parsedUri),
    playbackGatewayRequestPathLabel: _extractPath(parsedUri),
    playbackModeLabel: playbackModeLabel,
    playbackDemuxerFormatLabel: _trimmedNonEmpty(fileFormat) ?? '--',
    playbackStreamTypeLabel: _resolveStreamType(fileFormat, parsedUri, l10n),
    playbackSourceBufferLabel: _buildBufferLabel(
      cacheDurationSeconds: bufferCacheDurationSeconds,
      forwardBytes: bufferForwardBytes,
    ),
    playbackSourceDownloadRateLabel: _formatDownloadRateLabel(
      downloadRateBytesPerSecond,
    ),
    interleaveStatusLabel: effectiveInterleaveStatusLabel,
    interleaveDetailLabel: interleaveDetailLabel,
  );
}

String _resolveStreamType(
  String? fileFormat,
  Uri? parsedUri,
  AppLocalizations l10n,
) {
  final formats = (fileFormat ?? '')
      .toLowerCase()
      .split(',')
      .map((s) => s.trim())
      .toSet();
  if (formats.contains('hls') || formats.contains('applehttp')) return 'HLS';
  final scheme = parsedUri?.scheme.toLowerCase();
  if ((scheme == 'http' || scheme == 'https') &&
      formats.any(_kHttpFileFormats.contains)) {
    return l10n.widgetMoviePlayerHttpStream;
  }
  return l10n.widgetMoviePlayerModeUnconfirmed;
}

String? _extractHost(Uri? uri) {
  final host = _trimmedNonEmpty(uri?.host);
  if (uri == null || host == null) return null;
  return (uri.hasPort && uri.port != 0) ? '$host:${uri.port}' : host;
}

String? _extractPath(Uri? uri) {
  final path = _trimmedNonEmpty(uri?.path);
  return (path == null || path == '/') ? null : path;
}

String? _buildBufferLabel({
  required double? cacheDurationSeconds,
  required int? forwardBytes,
}) {
  final durationText =
      (cacheDurationSeconds != null &&
          cacheDurationSeconds.isFinite &&
          cacheDurationSeconds > 0)
      ? '${cacheDurationSeconds.toStringAsFixed(1)}s'
      : null;
  final bytesText = (forwardBytes != null && forwardBytes > 0)
      ? formatFileSize(
          forwardBytes,
          maxDecimals: forwardBytes >= 1024 * 1024 * 1024 ? 2 : 1,
        )
      : null;
  if (durationText != null && bytesText != null) {
    return '$durationText / $bytesText';
  }
  return durationText ?? bytesText;
}

String? _formatDownloadRateLabel(double? bytesPerSecond) {
  if (bytesPerSecond == null ||
      !bytesPerSecond.isFinite ||
      bytesPerSecond <= 0) {
    return null;
  }
  final maxDecimals = bytesPerSecond >= 1024 * 1024 * 1024 ? 2 : 1;
  return '${formatFileSize(bytesPerSecond.round(), maxDecimals: maxDecimals)}/s';
}

@visibleForTesting
double? calculateMoviePlayerActualOutputFpsEstimate({
  required double? targetFps,
  required double? renderDropPerSecond,
  required double? decoderDropPerSecond,
}) {
  if (targetFps == null ||
      !targetFps.isFinite ||
      targetFps <= 0 ||
      renderDropPerSecond == null ||
      decoderDropPerSecond == null) {
    return null;
  }
  final effectiveDrop = renderDropPerSecond + decoderDropPerSecond;
  if (!effectiveDrop.isFinite || effectiveDrop < 0) return null;
  final estimated = targetFps - effectiveDrop;
  if (!estimated.isFinite) return null;
  return estimated <= 0 ? 0 : estimated;
}

String _buildDecodingModeLabel({
  required String? hwdecCurrent,
  required String? hwPixelformat,
  required AppLocalizations l10n,
}) {
  final hwdec = _trimmedNonEmpty(hwdecCurrent);
  if (hwdec != null) {
    final lower = hwdec.toLowerCase();
    if (lower == 'no') return l10n.widgetMoviePlayerSoftwareDecode;
    return lower == 'yes'
        ? l10n.widgetMoviePlayerHardwareDecode
        : l10n.widgetMoviePlayerHardwareDecodeWith(hwdec);
  }
  return _trimmedNonEmpty(hwPixelformat) != null
      ? l10n.widgetMoviePlayerHardwareDecode
      : l10n.commonUnknown;
}

String _buildResolutionLabel({required int? width, required int? height}) =>
    (width == null || height == null || width <= 0 || height <= 0)
    ? '--'
    : '${width}x$height';

String _buildPixelFormatLabel(VideoParams videoParams) {
  final pixelFormat = _trimmedNonEmpty(videoParams.pixelformat);
  final hwPixelFormat = _trimmedNonEmpty(videoParams.hwPixelformat);
  if (pixelFormat != null && hwPixelFormat != null) {
    return '$pixelFormat / hw: $hwPixelFormat';
  }
  if (hwPixelFormat != null) return 'hw: $hwPixelFormat';
  return pixelFormat ?? '--';
}

String _buildAudioChannelsLabel(
  String? channelsText,
  int? channelCount,
  AppLocalizations l10n,
) {
  if (_trimmedNonEmpty(channelsText) case final text?) return text;
  if (channelCount != null && channelCount > 0) {
    return l10n.widgetMoviePlayerAudioChannels(channelCount);
  }
  return '--';
}

String _formatSampleRateLabel(int? sampleRate) {
  if (sampleRate == null || sampleRate <= 0) return '--';
  return sampleRate % 1000 == 0
      ? '${sampleRate ~/ 1000} kHz'
      : '${(sampleRate / 1000).toStringAsFixed(1)} kHz';
}

String _formatFpsLabel(double? fps) {
  if (fps == null || fps <= 0) return '--';
  if ((fps - fps.roundToDouble()).abs() < 0.001) return '${fps.round()} fps';
  final formatted = fps
      .toStringAsFixed(2)
      .replaceFirst(RegExp(r'0+$'), '')
      .replaceFirst(RegExp(r'\.$'), '');
  return '$formatted fps';
}

String _formatBitrateLabel(double? bitrate) {
  if (bitrate == null || bitrate <= 0) return '--';
  final mbps = bitrate / 1000000;
  return '${mbps.toStringAsFixed(mbps >= 10 ? 1 : 2)} Mbps';
}

String _formatCounterWithRateLabel({
  required double? count,
  required double? perSecond,
  required AppLocalizations l10n,
}) {
  final parts = <String>[
    if (count case final c? when c.isFinite && c >= 0)
      l10n.widgetMoviePlayerCounterTotal(_formatCounterValue(c)),
    if (perSecond case final p? when p.isFinite && p >= 0)
      l10n.widgetMoviePlayerCounterPerSecond(_formatCounterValue(p)),
  ];
  return parts.isEmpty ? '--' : parts.join(' · ');
}

String _formatCounterValue(double value) =>
    (value - value.roundToDouble()).abs() < 0.001
    ? value.round().toString()
    : value.toStringAsFixed(2);

String _buildDynamicRangeLabel(VideoParams videoParams, AppLocalizations l10n) {
  final light = videoParams.light?.trim().toLowerCase();
  final gamma = videoParams.gamma?.trim().toLowerCase();
  final primaries = videoParams.primaries?.trim().toLowerCase();
  final sigPeak = videoParams.sigPeak;
  if (light == 'hdr' ||
      gamma == 'pq' ||
      gamma == 'hlg' ||
      primaries == 'bt.2020' ||
      primaries == 'bt2020' ||
      (sigPeak != null && sigPeak > 1.2)) {
    return 'HDR';
  }
  if (light == 'sdr' || gamma == 'bt.1886') return 'SDR';
  return l10n.commonUnknown;
}

String _buildDynamicRangeDetailLabel(
  VideoParams videoParams,
  AppLocalizations l10n,
) {
  final parts = <String>[
    if (_trimmedNonEmpty(videoParams.primaries) case final p?)
      '${l10n.moviePlayerPrimaries} $p',
    if (_trimmedNonEmpty(videoParams.gamma) case final g?)
      '${l10n.moviePlayerGamma} $g',
    if (_trimmedNonEmpty(videoParams.light) case final l?)
      '${l10n.moviePlayerColorLight} $l',
    if (videoParams.sigPeak case final peak? when peak > 0)
      l10n.widgetMoviePlayerPeak(peak.toStringAsFixed(2)),
  ];
  return parts.isEmpty ? '--' : parts.join(' · ');
}

String? _trimmedNonEmpty(String? value) {
  final normalized = value?.trim();
  return (normalized == null || normalized.isEmpty) ? null : normalized;
}

class MoviePlayerPlaybackInfoPanel extends StatelessWidget {
  const MoviePlayerPlaybackInfoPanel({
    super.key,
    required this.infoListenable,
    this.mediaInfo,
  });

  final ValueListenable<MoviePlayerPlaybackInfoSnapshot> infoListenable;
  final MoviePlayerMediaInfo? mediaInfo;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final gap = SizedBox(height: context.appSpacing.md);
    return ValueListenableBuilder<MoviePlayerPlaybackInfoSnapshot>(
      valueListenable: infoListenable,
      builder: (context, info, _) {
        final mediaInfo = this.mediaInfo;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.widgetMoviePlayerInfoTooltip,
              key: const Key('movie-player-info-panel-title'),
              style: context.appText.title,
            ),
            gap,
            Expanded(
              child: ListView(
                children: [
                  _PlaybackInfoSection(
                    title: l10n.widgetMoviePlayerSectionPlaybackChain,
                    rows: [
                      if (info.playbackGatewayHostLabel case final host?)
                        _PlaybackInfoRow(
                          l10n.widgetMoviePlayerGatewayHost,
                          host,
                          'playback-gateway-host',
                          copyable: true,
                        ),
                      if (info.playbackGatewayRequestPathLabel case final path?)
                        _PlaybackInfoRow(
                          l10n.widgetMoviePlayerGatewayPath,
                          path,
                          'playback-gateway-path',
                          copyable: true,
                        ),
                      _PlaybackInfoRow(
                        l10n.widgetMoviePlayerPlaybackMode,
                        info.playbackModeLabel ??
                            l10n.widgetMoviePlayerModePending,
                        'playback-mode',
                      ),
                      _PlaybackInfoRow(
                        l10n.widgetMoviePlayerStreamType,
                        info.playbackStreamTypeLabel ??
                            l10n.widgetMoviePlayerModeUnconfirmed,
                        'stream-type',
                      ),
                      _PlaybackInfoRow(
                        l10n.widgetMoviePlayerDemuxerFormat,
                        info.playbackDemuxerFormatLabel,
                        'playback-demuxer-format',
                      ),
                      if (info.interleaveStatusLabel case final status?)
                        _PlaybackInfoRow(
                          l10n.widgetMoviePlayerInterleave,
                          info.interleaveDetailLabel == null
                              ? status
                              : '$status · ${info.interleaveDetailLabel}',
                          'interleave',
                          warning: true,
                        ),
                      if (info.playbackSourceBufferLabel case final buffer?)
                        _PlaybackInfoRow(
                          l10n.widgetMoviePlayerBuffer,
                          buffer,
                          'playback-source-buffer',
                        ),
                      if (info.playbackSourceDownloadRateLabel case final rate?)
                        _PlaybackInfoRow(
                          l10n.widgetMoviePlayerDownloadRate,
                          rate,
                          'playback-source-download-rate',
                        ),
                    ],
                  ),
                  if (mediaInfo != null) ...[
                    _PlaybackInfoSection(
                      title: l10n.widgetMoviePlayerSectionMedia,
                      rows: [
                        if (mediaInfo.movieNumber?.trim() case final number?
                            when number.isNotEmpty)
                          _PlaybackInfoRow(
                            l10n.widgetMoviePlayerMovieNumber,
                            number,
                            'media-movie-number',
                            copyable: true,
                          ),
                        _PlaybackInfoRow(
                          l10n.widgetMoviePlayerStorageSource,
                          mediaInfo.sourceLabel,
                          'media-source',
                        ),
                        _PlaybackInfoRow(
                          l10n.widgetMoviePlayerMediaLibrary,
                          mediaInfo.libraryLabel,
                          'media-library',
                        ),
                        _PlaybackInfoRow(
                          l10n.widgetMoviePlayerFileSize,
                          mediaInfo.fileSizeLabel,
                          'media-file-size',
                        ),
                        _PlaybackInfoRow(
                          l10n.widgetMoviePlayerDuration,
                          mediaInfo.durationLabel,
                          'media-duration',
                        ),
                        _PlaybackInfoRow(
                          l10n.widgetMoviePlayerRecordedResolution,
                          mediaInfo.resolutionLabel,
                          'media-resolution',
                        ),
                      ],
                    ),
                    gap,
                  ],
                  _PlaybackInfoSection(
                    title: l10n.widgetMoviePlayerSectionDecode,
                    rows: [
                      _PlaybackInfoRow(
                        l10n.widgetMoviePlayerDecodeMode,
                        info.decodingModeLabel,
                        'decoding-mode',
                      ),
                      _PlaybackInfoRow(
                        l10n.widgetMoviePlayerDynamicRange,
                        info.dynamicRangeLabel,
                        'dynamic-range',
                      ),
                      _PlaybackInfoRow(
                        l10n.widgetMoviePlayerDynamicRangeDetail,
                        info.dynamicRangeDetailLabel,
                        'dynamic-range-detail',
                      ),
                    ],
                  ),
                  gap,
                  _PlaybackInfoSection(
                    title: l10n.widgetMoviePlayerSectionVideo,
                    rows: [
                      _PlaybackInfoRow(
                        l10n.widgetMoviePlayerCodec,
                        info.videoCodecLabel,
                        'video-codec',
                      ),
                      _PlaybackInfoRow(
                        l10n.widgetMoviePlayerDecoder,
                        info.videoDecoderLabel,
                        'video-decoder',
                      ),
                      _PlaybackInfoRow(
                        l10n.widgetMoviePlayerResolution,
                        info.videoResolutionLabel,
                        'video-resolution',
                      ),
                      _PlaybackInfoRow(
                        l10n.widgetMoviePlayerMediaFrameRate,
                        info.mediaFrameRateLabel,
                        'video-media-fps',
                      ),
                      _PlaybackInfoRow(
                        l10n.widgetMoviePlayerFilterChainFrameRate,
                        info.filterChainFrameRateLabel,
                        'video-filter-fps',
                      ),
                      _PlaybackInfoRow(
                        l10n.widgetMoviePlayerActualOutputFrameRate,
                        info.actualOutputFrameRateLabel,
                        'video-actual-fps',
                      ),
                      _PlaybackInfoRow(
                        l10n.widgetMoviePlayerBitrate,
                        info.videoBitrateLabel,
                        'video-bitrate',
                      ),
                      _PlaybackInfoRow(
                        l10n.widgetMoviePlayerRenderDropped,
                        info.renderDropFrameLabel,
                        'video-render-drop',
                      ),
                      _PlaybackInfoRow(
                        l10n.widgetMoviePlayerDecodeDropped,
                        info.decoderDropFrameLabel,
                        'video-decoder-drop',
                      ),
                      _PlaybackInfoRow(
                        l10n.widgetMoviePlayerDelayedFrames,
                        info.delayedFrameLabel,
                        'video-delayed-frame',
                      ),
                      if (info.mistimedFrameLabel != '--')
                        _PlaybackInfoRow(
                          l10n.widgetMoviePlayerMistimedFrames,
                          info.mistimedFrameLabel,
                          'video-mistimed-frame',
                        ),
                      _PlaybackInfoRow(
                        l10n.widgetMoviePlayerPixelFormat,
                        info.videoPixelFormatLabel,
                        'video-pixelformat',
                      ),
                    ],
                  ),
                  gap,
                  _PlaybackInfoSection(
                    title: l10n.widgetMoviePlayerSectionAudio,
                    rows: [
                      _PlaybackInfoRow(
                        l10n.widgetMoviePlayerCodec,
                        info.audioCodecLabel,
                        'audio-codec',
                      ),
                      _PlaybackInfoRow(
                        l10n.widgetMoviePlayerChannels,
                        info.audioChannelsLabel,
                        'audio-channels',
                      ),
                      _PlaybackInfoRow(
                        l10n.widgetMoviePlayerSampleRate,
                        info.audioSampleRateLabel,
                        'audio-sample-rate',
                      ),
                      _PlaybackInfoRow(
                        l10n.widgetMoviePlayerBitrate,
                        info.audioBitrateLabel,
                        'audio-bitrate',
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _PlaybackInfoSection extends StatelessWidget {
  const _PlaybackInfoSection({required this.title, required this.rows});

  final String title;
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: spacing.xs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: context.appText.body),
          SizedBox(height: spacing.sm),
          for (int i = 0; i < rows.length; i++) ...[
            rows[i],
            if (i != rows.length - 1) SizedBox(height: spacing.xs),
          ],
          SizedBox(height: spacing.sm),
          Divider(height: 1, color: context.appColors.borderSubtle),
          SizedBox(height: spacing.sm),
        ],
      ),
    );
  }
}

class _PlaybackInfoRow extends StatelessWidget {
  const _PlaybackInfoRow(
    this.label,
    this.value,
    this.keySuffix, {
    this.copyable = false,
    this.warning = false,
  });

  final String label;
  final String value;
  final String keySuffix;
  final bool copyable;
  final bool warning;

  Future<void> _handleCopy(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return copyTextWithToast(
      value,
      successMessage: l10n.widgetMoviePlayerCopied,
      failureMessage: l10n.commonCopyFailed,
      successTone: AppToastTone.success,
    );
  }

  @override
  Widget build(BuildContext context) {
    final caption = context.appText.caption;
    final palette = context.appTextPalette;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: _kLabelColumnWidth,
          child: Text(
            label,
            style: warning
                ? caption.copyWith(
                    fontWeight: FontWeight.w500,
                    color: palette.error,
                  )
                : caption,
          ),
        ),
        SizedBox(width: context.appSpacing.sm),
        Expanded(
          child: Text(
            value,
            key: Key('movie-player-info-value-$keySuffix'),
            style: warning
                ? caption.copyWith(
                    fontWeight: FontWeight.w600,
                    color: palette.error,
                  )
                : caption.copyWith(color: palette.primary),
          ),
        ),
        if (copyable) ...[
          SizedBox(width: context.appSpacing.xs),
          AppIconButton(
            key: Key('movie-player-info-copy-$keySuffix'),
            size: AppIconButtonSize.mini,
            tooltip: AppLocalizations.of(context).commonCopy,
            onPressed: () => _handleCopy(context),
            iconColor: palette.secondary,
            icon: const Icon(Icons.copy_rounded),
          ),
        ],
      ],
    );
  }
}
