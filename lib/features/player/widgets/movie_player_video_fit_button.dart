import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/media/providers/player_video_fit_preference_provider.dart';
import 'package:sakuramedia/features/player/widgets/movie_player_menu_widgets.dart';

/// 播放器顶栏画面比例切换按钮：适应 → 适宽 → 填充 → 拉伸。
class MoviePlayerVideoFitButton extends ConsumerWidget {
  const MoviePlayerVideoFitButton({super.key});

  String _label(PlayerVideoFitMode mode, bool isZh) {
    return switch (mode) {
      PlayerVideoFitMode.contain => isZh ? '适应' : 'Fit',
      PlayerVideoFitMode.fitWidth => isZh ? '适宽' : 'Width',
      PlayerVideoFitMode.cover => isZh ? '填充' : 'Cover',
      PlayerVideoFitMode.fill => isZh ? '拉伸' : 'Fill',
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode =
        ref.watch(playerVideoFitPreferenceControllerProvider).value ??
        PlayerVideoFitMode.contain;
    final isZh = Localizations.localeOf(
      context,
    ).languageCode.toLowerCase().startsWith('zh');
    final label = _label(mode, isZh);
    final tooltip = isZh ? '画面比例：$label（点击切换）' : 'Aspect ratio: $label';
    return MoviePlayerControlTextButton(
      key: const Key('movie-player-video-fit-button'),
      label: label,
      active: mode != PlayerVideoFitMode.contain,
      tooltip: tooltip,
      onTap: () {
        ref.read(playerVideoFitPreferenceControllerProvider.notifier).cycle();
      },
    );
  }
}
