import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/session/providers/session_store_provider.dart';
import 'package:sakuramedia/features/player/data/external_player_channel.dart';
import 'package:sakuramedia/features/player/data/external_player_models.dart';
import 'package:sakuramedia/features/player/providers/external_player_preference_provider.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_text_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_inline_spinner.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_settings_group.dart';

/// 外部播放器设置的共用内容；移动与桌面使用同一份选择和持久化逻辑。
class ExternalPlayerSettingsContent extends ConsumerStatefulWidget {
  const ExternalPlayerSettingsContent({super.key, this.active = true});

  final bool active;

  @override
  ConsumerState<ExternalPlayerSettingsContent> createState() =>
      _ExternalPlayerSettingsContentState();
}

class _ExternalPlayerSettingsContentState
    extends ConsumerState<ExternalPlayerSettingsContent> {
  List<ExternalPlayerApp> _players = const <ExternalPlayerApp>[];
  bool _isLoading = true;
  bool _initialized = false;

  @override
  void initState() {
    super.initState();
    _loadIfActive();
  }

  @override
  void didUpdateWidget(covariant ExternalPlayerSettingsContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    _loadIfActive();
  }

  void _loadIfActive() {
    if (!widget.active || _initialized) return;
    _initialized = true;
    _loadPlayers();
  }

  Future<void> _loadPlayers() async {
    setState(() => _isLoading = true);
    final baseUrl = ref.read(sessionStoreProvider).baseUrl;
    final players = await const ExternalPlayerChannel().listPlayers(
      sampleUrl: baseUrl.isNotEmpty ? baseUrl : null,
    );
    if (!mounted) return;
    setState(() {
      _players = players;
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!_initialized) return const SizedBox.shrink();

    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);
    final selection = ref.watch(externalPlayerPreferenceProvider).value;
    final preference = ref.read(externalPlayerPreferenceProvider.notifier);
    final selectedPlayerId = selection?.playerId;
    final playbackMode =
        selection?.playbackMode ?? ExternalPlaybackMode.followBackend;
    final checkMark = Icon(
      Icons.check_circle_rounded,
      size: context.appComponentTokens.iconSizeMd,
      color: Theme.of(context).colorScheme.primary,
    );

    final cells = <Widget>[
      AppSettingCell(
        key: const Key('external-player-in-app'),
        icon: Icons.phonelink_ring_outlined,
        title: l10n.externalPlayerInAppTitle,
        subtitle: l10n.externalPlayerInAppSubtitle,
        trailing: selectedPlayerId == null ? checkMark : null,
        onTap: selection == null ? null : preference.useInAppPlayer,
      ),
      for (final player in _players)
        AppSettingCell(
          key: Key('external-player-${player.id}'),
          icon: Icons.ondemand_video_outlined,
          title: player.label,
          trailing: selectedPlayerId == player.id ? checkMark : null,
          onTap: selection == null
              ? null
              : () => preference.selectExternalPlayer(
                  playerId: player.id,
                  label: player.label,
                ),
        ),
      if (_isLoading)
        AppSettingCell(
          title: l10n.externalPlayerDetecting,
          trailing: const AppInlineSpinner(),
        ),
      if (!_isLoading && _players.isEmpty)
        AppSettingCell(
          icon: Icons.video_library_outlined,
          title: l10n.externalPlayerNoneFound,
          subtitle: l10n.externalPlayerNoneFoundSubtitle,
        ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.externalPlayerIntro, style: context.appText.caption),
        SizedBox(height: spacing.lg),
        Row(
          children: [
            Expanded(
              child: Text(
                l10n.externalPlayerDefaultPlayer,
                style: context.appText.bodyMid,
              ),
            ),
            AppTextButton(
              key: const Key('external-player-refresh'),
              label: l10n.externalPlayerRescan,
              size: AppTextButtonSize.small,
              onPressed: _isLoading ? null : _loadPlayers,
            ),
          ],
        ),
        SizedBox(height: spacing.sm),
        AppSettingsGroup(
          footer: l10n.externalPlayerGroupFooter,
          children: cells,
        ),
        SizedBox(height: spacing.xl),
        Text(l10n.externalPlayerPlaybackMode, style: context.appText.bodyMid),
        SizedBox(height: spacing.sm),
        RadioGroup<ExternalPlaybackMode>(
          groupValue: playbackMode,
          onChanged: (mode) {
            if (mode != null && selection != null) {
              preference.selectPlaybackMode(mode);
            }
          },
          child: AppSettingsGroup(
            footer: l10n.externalPlayerModeFooter,
            children: [
              for (final mode in ExternalPlaybackMode.values)
                _buildPlaybackModeOption(
                  context,
                  mode: mode,
                  selected: mode == playbackMode,
                  enabled: selection != null,
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPlaybackModeOption(
    BuildContext context, {
    required ExternalPlaybackMode mode,
    required bool selected,
    required bool enabled,
  }) {
    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);
    final (title, description) = switch (mode) {
      ExternalPlaybackMode.followBackend => (
        l10n.externalPlayerModeFollowBackendTitle,
        l10n.externalPlayerModeFollowBackendDescription,
      ),
      ExternalPlaybackMode.proxy => (
        l10n.externalPlayerModeProxyTitle,
        l10n.externalPlayerModeProxyDescription,
      ),
      ExternalPlaybackMode.redirect => (
        l10n.externalPlayerModeRedirectTitle,
        l10n.externalPlayerModeRedirectDescription,
      ),
    };
    return Material(
      key: Key('external-playback-mode-${mode.name}'),
      color: Colors.transparent,
      child: RadioListTile<ExternalPlaybackMode>(
        value: mode,
        enabled: enabled,
        selected: selected,
        controlAffinity: ListTileControlAffinity.trailing,
        contentPadding: EdgeInsets.symmetric(
          horizontal: spacing.lg,
          vertical: spacing.xs,
        ),
        title: Text(
          title,
          style: selected
              ? context.appText.body.copyWith(
                  fontWeight: FontWeight.w500,
                  color: context.appTextPalette.accent,
                )
              : context.appText.body,
        ),
        subtitle: Text(description, style: context.appText.caption),
      ),
    );
  }
}
