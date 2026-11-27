import 'dart:async';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart';
import 'package:sakuramedia/core/format/media_timecode.dart';
import 'package:sakuramedia/theme.dart';

/// 合集「合并播放」模式下的进度条：把每集时长累加成虚拟总时长，
/// 把当前集 + 集内 position 折算成虚拟总位置。
class MergedPositionIndicator extends StatefulWidget {
  const MergedPositionIndicator({
    super.key,
    required this.player,
    required this.episodeDurationsSeconds,
    required this.onSeekGlobalSeconds,
  });

  final Player player;
  final List<int> episodeDurationsSeconds;
  final ValueChanged<int> onSeekGlobalSeconds;

  @override
  State<MergedPositionIndicator> createState() =>
      _MergedPositionIndicatorState();
}

class _MergedPositionIndicatorState extends State<MergedPositionIndicator> {
  StreamSubscription<Duration>? _positionSub;
  StreamSubscription<Playlist>? _playlistSub;
  Duration _position = Duration.zero;
  int _episode = 0;
  double? _dragValue;
  late List<int> _cumulative;

  @override
  void initState() {
    super.initState();
    _recomputeCumulative();
    _episode = _clampEpisode(widget.player.state.playlist.index);
    _position = widget.player.state.position;
    _positionSub = widget.player.stream.position.listen((position) {
      if (!mounted || _dragValue != null) {
        return;
      }
      final liveEpisode = _clampEpisode(widget.player.state.playlist.index);
      setState(() {
        _position = position;
        _episode = liveEpisode;
      });
    });
    _playlistSub = widget.player.stream.playlist.listen((playlist) {
      if (!mounted) {
        return;
      }
      setState(() => _episode = _clampEpisode(playlist.index));
    });
  }

  @override
  void didUpdateWidget(covariant MergedPositionIndicator oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!listEquals(
      oldWidget.episodeDurationsSeconds,
      widget.episodeDurationsSeconds,
    )) {
      _recomputeCumulative();
      _dragValue = null;
      _episode = _clampEpisode(widget.player.state.playlist.index);
      _position = widget.player.state.position;
    }
  }

  @override
  void dispose() {
    _positionSub?.cancel();
    _playlistSub?.cancel();
    super.dispose();
  }

  void _recomputeCumulative() {
    final cumulative = <int>[0];
    var acc = 0;
    for (final duration in widget.episodeDurationsSeconds) {
      acc += duration > 0 ? duration : 0;
      cumulative.add(acc);
    }
    _cumulative = cumulative;
  }

  int _clampEpisode(int index) {
    final count = widget.episodeDurationsSeconds.length;
    if (count <= 0) {
      return 0;
    }
    return index.clamp(0, count - 1);
  }

  int get _totalSeconds => _cumulative.isEmpty ? 0 : _cumulative.last;

  double get _displaySeconds {
    final drag = _dragValue;
    if (drag != null) {
      return drag;
    }
    if (_cumulative.length <= _episode || _totalSeconds <= 0) {
      return 0;
    }
    final position = (_cumulative[_episode] + _position.inSeconds).toDouble();
    return position.clamp(0.0, _totalSeconds.toDouble());
  }

  @override
  Widget build(BuildContext context) {
    final total = _totalSeconds;
    final current = _displaySeconds;
    final primary = Theme.of(context).colorScheme.primary;
    final textStyle = context.appText.caption.copyWith(
      color: Colors.white,
      fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
    );
    return Expanded(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: context.appSpacing.sm),
        child: Row(
          children: [
            Text(formatMediaTimecode(current.round()), style: textStyle),
            const SizedBox(width: 12),
            Expanded(
              child: SliderTheme(
                data: SliderThemeData(
                  trackHeight: 6,
                  activeTrackColor: primary,
                  inactiveTrackColor: Colors.white24,
                  thumbColor: primary,
                  overlayColor: primary.withValues(alpha: 0.2),
                  thumbShape: const RoundSliderThumbShape(
                    enabledThumbRadius: 7,
                  ),
                  overlayShape: const RoundSliderOverlayShape(
                    overlayRadius: 14,
                  ),
                ),
                child: Slider(
                  key: const Key('merged-position-indicator-slider'),
                  value: current.clamp(0.0, total.toDouble()),
                  min: 0,
                  max: total > 0 ? total.toDouble() : 1,
                  onChanged: total > 0
                      ? (value) => setState(() => _dragValue = value)
                      : null,
                  onChangeEnd: total > 0
                      ? (value) {
                          setState(() => _dragValue = null);
                          widget.onSeekGlobalSeconds(value.round());
                        }
                      : null,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Text(formatMediaTimecode(total), style: textStyle),
          ],
        ),
      ),
    );
  }
}
