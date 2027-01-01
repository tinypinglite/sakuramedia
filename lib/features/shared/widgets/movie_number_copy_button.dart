import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_icon_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:skeletonizer/skeletonizer.dart';

/// 复制影片番号到剪贴板并给出统一轻提示。
Future<void> copyMovieNumber(BuildContext context, String movieNumber) async {
  final trimmed = movieNumber.trim();
  if (trimmed.isEmpty) return;
  final l10n = AppLocalizations.of(context);
  await copyTextWithToast(
    trimmed,
    successMessage: l10n.commonTextCopied(trimmed),
    failureMessage: l10n.commonCopyFailed,
  );
}

/// 紧贴番号展示的紧凑复制图标按钮（骨架屏下自动隐藏，不画占位方块）。
class MovieNumberCopyButton extends StatelessWidget {
  const MovieNumberCopyButton({super.key, required this.movieNumber});

  final String movieNumber;

  @override
  Widget build(BuildContext context) {
    final trimmed = movieNumber.trim();
    if (trimmed.isEmpty) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    return Skeleton.ignore(
      child: AppIconButton(
        icon: const Icon(Icons.copy_rounded),
        size: AppIconButtonSize.mini,
        iconColor: context.appTextPalette.muted,
        tooltip: l10n.commonCopyMovieNumber,
        semanticLabel: l10n.commonCopyMovieNumber,
        onPressed: () => copyMovieNumber(context, trimmed),
      ),
    );
  }
}
