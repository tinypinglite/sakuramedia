import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/providers/api_providers.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/features/actors/data/actor_dto.dart';
import 'package:sakuramedia/features/actors/widgets/actor_summary_card.dart';
import 'package:sakuramedia/features/media/widgets/media_tag_filter_section.dart';
import 'package:sakuramedia/features/movies/data/movie_filter_state.dart';
import 'package:sakuramedia/features/movies/providers/tag_selection_provider.dart';
import 'package:sakuramedia/features/movies/widgets/movie_actor_picker_sheet.dart';
import 'package:sakuramedia/features/movies/widgets/movie_filter_sections.dart';
import 'package:sakuramedia/features/movies/widgets/tag_selector_panel.dart';
import 'package:sakuramedia/features/playlists/data/playlist_dto.dart';
import 'package:sakuramedia/features/playlists/providers/playlist_filter_state.dart';
import 'package:sakuramedia/features/playlists/widgets/smart_playlist_draft.dart';
import 'package:sakuramedia/features/settings/providers/plugins_provider.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_text_button.dart';
import 'package:sakuramedia/widgets/base/forms/app_filter_chip.dart';
import 'package:sakuramedia/widgets/base/forms/app_text_field.dart';
import 'package:sakuramedia/widgets/base/interaction/app_interactive_surface.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_content_card.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_pill.dart';
import 'package:sakuramedia/widgets/base/overlays/app_adaptive_modal.dart';
import 'package:sakuramedia/widgets/base/overlays/app_bottom_form_sheet.dart';

export 'package:sakuramedia/features/playlists/widgets/smart_playlist_draft.dart';

/// 智能列表的新建/编辑弹层。
Future<PlaylistDto?> showSmartPlaylistEditor(
  BuildContext context, {
  PlaylistDto? playlist,
}) {
  return showAppAdaptiveModal<PlaylistDto>(
    context: context,
    modalKey: const Key('smart-playlist-editor-modal'),
    desktopWidth: context.appLayoutTokens.dialogWidthMd,
    builder: (_) => SmartPlaylistEditor(playlist: playlist),
  );
}

class SmartPlaylistEditor extends ConsumerStatefulWidget {
  const SmartPlaylistEditor({super.key, this.playlist});

  /// 为空表示新建；非空表示编辑该智能列表。
  final PlaylistDto? playlist;

  @override
  ConsumerState<SmartPlaylistEditor> createState() =>
      _SmartPlaylistEditorState();
}

class _SmartPlaylistEditorState extends ConsumerState<SmartPlaylistEditor> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _descriptionController;
  late final TagSelectionScope _tagSelectionScope;

  late SmartPlaylistDraft _draft;
  final Map<int, ActorListItemDto> _actorById = {};

  bool _isSubmitting = false;
  String? _errorMessage;

  bool get _isEditing => widget.playlist != null;

  @override
  void initState() {
    super.initState();
    final playlist = widget.playlist;
    final smart = playlist?.smartFilter;
    _nameController = TextEditingController(text: playlist?.name ?? '');
    _descriptionController = TextEditingController(
      text: playlist?.description ?? '',
    );
    _draft = SmartPlaylistDraft.fromFilter(smart);
    _tagSelectionScope = TagSelectionScope.custom(
      instanceKey: 'smart-playlist-editor:${playlist?.id ?? 'new'}',
      initialSelectedTagIds: smart?.tagIds ?? const <int>[],
      initialMatchMode: TagMatchModeX.fromApiValue(smart?.tagMatch ?? 'or'),
    );
    if (_draft.actorIds.isNotEmpty) {
      _loadActors(_draft.actorIds);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  void _updateDraft(SmartPlaylistDraft next) => setState(() => _draft = next);

  Future<void> _loadActors(List<int> actorIds) async {
    try {
      final api = ref.read(actorsApiProvider);
      final details = await Future.wait(
        actorIds.map((actorId) => api.getActorDetail(actorId: actorId)),
      );
      if (!mounted) return;
      setState(() {
        for (final detail in details) {
          _actorById[detail.summary.id] = detail.summary;
        }
      });
    } catch (_) {
      // 女优信息加载失败时保留 actor_ids，保存不会丢条件。
    }
  }

  Future<void> _pickActors() async {
    final picked = await showMovieActorPickerSheet(
      context,
      actorsApi: ref.read(actorsApiProvider),
      existingActorIds: _draft.actorIds.toSet(),
    );
    if (!mounted || picked == null || picked.isEmpty) return;
    final nextIds = [..._draft.actorIds];
    setState(() {
      for (final actor in picked) {
        if (!nextIds.contains(actor.id)) nextIds.add(actor.id);
        _actorById[actor.id] = actor;
      }
      _draft = _draft.copyWith(actorIds: nextIds);
    });
  }

  void _removeActor(int actorId) {
    setState(() {
      _actorById.remove(actorId);
      _draft = _draft.copyWith(
        actorIds: [
          for (final id in _draft.actorIds)
            if (id != actorId) id,
        ],
      );
    });
  }

  Set<T> _toggledSet<T>(Set<T> source, T value) {
    final next = Set<T>.of(source);
    if (!next.remove(value)) next.add(value);
    return next;
  }

  void _toggleStatus(MovieStatusFilter status) {
    final next = _toggledSet(_draft.statuses, status);
    // 分辨率只在「可播放」下生效，取消可播放时同步清空，避免留下隐形条件。
    _updateDraft(
      _draft.copyWith(
        statuses: next,
        resolutions: next.contains(MovieStatusFilter.playable)
            ? null
            : const <PlaylistResolutionFilter>{},
      ),
    );
  }

  Future<void> _submit() async {
    if (_isSubmitting || !(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });
    final tagSelection = ref.read(tagSelectionProvider(_tagSelectionScope));
    final statsEnabled = ref.read(statsFeaturesEnabledProvider);
    // 统计能力关闭时编辑器隐藏了热度条件；保存时同步清理，避免写回看不见的条件。
    final draft = statsEnabled
        ? _draft
        : _draft.copyWith(
            sortField: visiblePlaylistSortField(
              _draft.sortField,
              statsEnabled: false,
            ),
            interaction: MovieInteractionFilter.initial,
          );
    final filter = draft.toFilterJson(
      tagIds: tagSelection.selectedTagIds,
      tagMatch: tagSelection.matchMode,
    );
    final api = ref.read(playlistsApiProvider);
    try {
      final result = _isEditing
          ? await api.updatePlaylist(
              playlistId: widget.playlist!.id,
              payload: UpdatePlaylistPayload(
                name: _nameController.text.trim(),
                description: _descriptionController.text.trim(),
                filter: filter,
              ),
            )
          : await api.createPlaylist(
              name: _nameController.text,
              description: _descriptionController.text,
              kind: PlaylistKind.smart,
              smartFilter: filter,
            );
      if (!mounted) return;
      Navigator.of(context).pop(result);
    } catch (error) {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      setState(() {
        _isSubmitting = false;
        _errorMessage = apiErrorMessage(
          error,
          fallback: l10n.smartPlaylistCreateFailed,
          l10n: l10n,
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AppBottomFormSheet(
      key: const Key('smart-playlist-editor-form'),
      formKey: _formKey,
      title: _isEditing
          ? l10n.smartPlaylistEditTitle
          : l10n.smartPlaylistCreateTitle,
      body: _buildBody(context, l10n),
      submitKey: const Key('smart-playlist-editor-submit'),
      submitLabel: _isEditing ? l10n.commonSave : l10n.playlistCreateAction,
      isSubmitting: _isSubmitting,
      onSubmit: _submit,
    );
  }

  Widget _buildBody(BuildContext context, AppLocalizations l10n) {
    final spacing = context.appSpacing;
    final statsEnabled = ref.watch(statsFeaturesEnabledProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: spacing.lg,
      children: [
        if (_errorMessage != null)
          Text(
            _errorMessage!,
            key: const Key('smart-playlist-editor-error'),
            style: context.appText.captionError,
          ),
        _buildBasicsCard(context, l10n),
        _buildActorsCard(context, l10n),
        _buildMultiChoiceCard<MovieStatusFilter>(
          context,
          cardKey: const Key('smart-playlist-status-card'),
          title: l10n.widgetMovieFilterStatusTitle,
          keyPrefix: 'smart-playlist-status',
          options: const [
            MovieStatusFilter.subscribed,
            MovieStatusFilter.unsubscribed,
            MovieStatusFilter.playable,
          ],
          selected: _draft.statuses,
          labelBuilder: (v) => v.labelWith(l10n),
          optionKeyBuilder: (v) => v.name,
          onToggle: _toggleStatus,
          onClear: () => _updateDraft(
            _draft.copyWith(
              statuses: const {},
              resolutions: const <PlaylistResolutionFilter>{},
            ),
          ),
          matchMode: _draft.statusMatch,
          matchKeyPrefix: 'smart-playlist-status-match',
          onMatchChanged: (v) => _updateDraft(_draft.copyWith(statusMatch: v)),
        ),
        _buildMultiChoiceCard<MovieWatchStatusFilter>(
          context,
          cardKey: const Key('smart-playlist-watch-status-card'),
          title: l10n.movieFilterWatchStatusTitle,
          keyPrefix: 'smart-playlist-watch-status',
          options: const [
            MovieWatchStatusFilter.unwatched,
            MovieWatchStatusFilter.watching,
            MovieWatchStatusFilter.watched,
          ],
          selected: _draft.watchStatuses,
          labelBuilder: (v) => v.labelWith(l10n),
          optionKeyBuilder: (v) => v.name,
          onToggle: (v) => _updateDraft(
            _draft.copyWith(
              watchStatuses: _toggledSet(_draft.watchStatuses, v),
            ),
          ),
          onClear: () => _updateDraft(_draft.copyWith(watchStatuses: const {})),
          matchMode: _draft.watchMatch,
          matchKeyPrefix: 'smart-playlist-watch-match',
          onMatchChanged: (v) => _updateDraft(_draft.copyWith(watchMatch: v)),
        ),
        _buildMultiChoiceCard<int>(
          context,
          cardKey: const Key('smart-playlist-years-card'),
          title: l10n.widgetMovieFilterYearTitle,
          keyPrefix: 'smart-playlist-year',
          options: [
            for (final option in buildDefaultMovieFilterYearOptions())
              option.year,
          ],
          selected: _draft.years,
          labelBuilder: (v) => '$v',
          onToggle: (v) => _updateDraft(
            _draft.copyWith(years: _toggledSet(_draft.years, v)),
          ),
          onClear: () => _updateDraft(_draft.copyWith(years: const {})),
        ),
        _buildMultiChoiceCard<PlaylistResolutionFilter>(
          context,
          cardKey: const Key('smart-playlist-resolutions-card'),
          title: l10n.widgetMovieFilterResolutionTitle,
          keyPrefix: 'smart-playlist-resolution',
          options: PlaylistResolutionFilter.values,
          selected: _draft.resolutions,
          labelBuilder: (v) => v.label,
          optionKeyBuilder: (v) => v.name,
          enabled: _draft.isResolutionEnabled,
          disabledHint: l10n.smartPlaylistResolutionRequiresPlayable,
          onToggle: (v) => _updateDraft(
            _draft.copyWith(resolutions: _toggledSet(_draft.resolutions, v)),
          ),
          onClear: () => _updateDraft(
            _draft.copyWith(resolutions: const <PlaylistResolutionFilter>{}),
          ),
        ),
        AppContentCard(
          key: const Key('smart-playlist-tags-card'),
          child: TagFilterSection(
            scope: _tagSelectionScope,
            selectionStyle: AppFilterChipSelectionStyle.accent,
          ),
        ),
        AppContentCard(
          key: const Key('smart-playlist-media-tags-card'),
          child: MediaTagFilterSection(
            selectionStyle: AppFilterChipSelectionStyle.accent,
            mediaTagIds: _draft.mediaTagIds,
            mediaTagMatch: _draft.mediaTagMatch,
            onChanged: (ids, matchMode) => _updateDraft(
              _draft.copyWith(mediaTagIds: ids, mediaTagMatch: matchMode),
            ),
          ),
        ),
        _buildRangesCard(context, statsEnabled: statsEnabled),
        _buildTypeCard(context, l10n),
        _buildSortCard(context, l10n, statsEnabled: statsEnabled),
      ],
    );
  }

  Widget _buildBasicsCard(BuildContext context, AppLocalizations l10n) {
    final spacing = context.appSpacing;
    return AppContentCard(
      key: const Key('smart-playlist-basics-card'),
      title: l10n.smartPlaylistBasicInfoTitle,
      headerBottomSpacing: spacing.md,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: spacing.sm,
        children: [
          AppTextField(
            fieldKey: const Key('smart-playlist-name-field'),
            controller: _nameController,
            label: l10n.smartPlaylistNameLabel,
            hintText: l10n.smartPlaylistNameHint,
            enabled: !_isSubmitting,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            validator: (value) => value == null || value.trim().isEmpty
                ? l10n.playlistNameRequired
                : null,
          ),
          AppTextField(
            fieldKey: const Key('smart-playlist-description-field'),
            controller: _descriptionController,
            hintText: l10n.playlistDescriptionHint,
            enabled: !_isSubmitting,
            maxLines: 2,
            minLines: 1,
          ),
        ],
      ),
    );
  }

  Widget _buildActorsCard(BuildContext context, AppLocalizations l10n) {
    final spacing = context.appSpacing;
    final tokens = context.appComponentTokens;
    return AppContentCard(
      key: const Key('smart-playlist-actors-card'),
      title: l10n.smartPlaylistActorsTitle,
      headerTrailing: _buildMatchToggle(
        mode: _draft.actorMatch,
        selectedCount: _draft.actorIds.length,
        buttonKeyPrefix: 'smart-playlist-actor-match',
        onChanged: (v) => _updateDraft(_draft.copyWith(actorMatch: v)),
      ),
      headerBottomSpacing: spacing.md,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: spacing.sm,
        children: [
          if (_draft.actorIds.isNotEmpty)
            Wrap(
              spacing: spacing.xs,
              runSpacing: spacing.xs,
              children: [
                for (final actorId in _draft.actorIds)
                  if (_actorById[actorId] case final actor?)
                    AppInteractiveSurface(
                      key: Key('smart-playlist-actor-chip-$actorId'),
                      onTap: _isSubmitting ? null : () => _removeActor(actorId),
                      focusRingRadius: context.appRadius.pillBorder,
                      child: AppPill(
                        label: actor.displayName,
                        leading: ActorAvatar(
                          imageUrl: actor.profileImage?.origin,
                          size: tokens.iconSizeSm,
                        ),
                        trailing: Icon(
                          Icons.close_rounded,
                          size: tokens.iconSizeXs,
                        ),
                      ),
                    ),
              ],
            ),
          AppTextButton(
            key: const Key('smart-playlist-add-actors'),
            label: l10n.smartPlaylistAddActorsAction,
            icon: const Icon(Icons.person_add_alt_1_rounded),
            emphasis: AppTextButtonEmphasis.accent,
            size: AppTextButtonSize.xSmall,
            onPressed: _isSubmitting ? null : _pickActors,
          ),
        ],
      ),
    );
  }

  Widget _buildMultiChoiceCard<T>(
    BuildContext context, {
    required Key cardKey,
    required String title,
    required String keyPrefix,
    required List<T> options,
    required Set<T> selected,
    required String Function(T value) labelBuilder,
    required ValueChanged<T> onToggle,
    required VoidCallback onClear,
    String Function(T value)? optionKeyBuilder,
    bool enabled = true,
    String? disabledHint,
    TagMatchMode? matchMode,
    String? matchKeyPrefix,
    ValueChanged<TagMatchMode>? onMatchChanged,
  }) {
    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);
    final chips = Wrap(
      spacing: spacing.xs,
      runSpacing: spacing.xs,
      children: [
        AppFilterChip(
          key: Key('$keyPrefix-all'),
          label: l10n.sharedInteractionUnlimited,
          selected: selected.isEmpty,
          selectionStyle: AppFilterChipSelectionStyle.accent,
          enabled: enabled,
          onPressed: enabled ? onClear : null,
        ),
        for (final option in options)
          AppFilterChip(
            key: Key('$keyPrefix-${optionKeyBuilder?.call(option) ?? option}'),
            label: labelBuilder(option),
            selected: selected.contains(option),
            selectionStyle: AppFilterChipSelectionStyle.accent,
            enabled: enabled,
            onPressed: enabled ? () => onToggle(option) : null,
          ),
      ],
    );

    return AppContentCard(
      key: cardKey,
      title: title,
      headerTrailing:
          matchMode != null && matchKeyPrefix != null && onMatchChanged != null
          ? _buildMatchToggle(
              mode: matchMode,
              selectedCount: selected.length,
              buttonKeyPrefix: matchKeyPrefix,
              onChanged: onMatchChanged,
            )
          : null,
      headerBottomSpacing: spacing.md,
      child: disabledHint != null && !enabled
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: spacing.xs,
              children: [
                chips,
                Text(disabledHint, style: context.appText.captionMuted),
              ],
            )
          : chips,
    );
  }

  Widget _buildRangesCard(BuildContext context, {required bool statsEnabled}) {
    return AppContentCard(
      key: const Key('smart-playlist-ranges-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: context.appSpacing.lg,
        children: [
          if (statsEnabled)
            MovieInteractionRangeFilterSectionGroup(
              filter: _draft.interaction,
              showHeader: false,
              onChanged: (v) => _updateDraft(_draft.copyWith(interaction: v)),
            ),
          MovieActorAgeRangeFilterSection(
            actorAgeMin: _draft.actorAgeMin,
            actorAgeMax: _draft.actorAgeMax,
            onChanged: (range) => _updateDraft(
              _draft.copyWith(actorAgeMin: range.$1, actorAgeMax: range.$2),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTypeCard(BuildContext context, AppLocalizations l10n) {
    final spacing = context.appSpacing;
    return AppContentCard(
      key: const Key('smart-playlist-type-card'),
      title: l10n.smartPlaylistTypeSectionTitle,
      headerBottomSpacing: spacing.md,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: spacing.md,
        children: [
          _SingleChoiceChipRow<MovieCollectionTypeFilter>(
            label: l10n.widgetMovieFilterCollectionTypeTitle,
            keyPrefix: 'smart-playlist-collection',
            options: const [
              MovieCollectionTypeFilter.all,
              MovieCollectionTypeFilter.single,
            ],
            selected: _draft.collectionType,
            labelBuilder: (v) => v == MovieCollectionTypeFilter.all
                ? l10n.sharedInteractionUnlimited
                : v.labelWith(l10n),
            keySuffixBuilder: (v) => v.name,
            onSelected: (v) => _updateDraft(_draft.copyWith(collectionType: v)),
          ),
          _SingleChoiceChipRow<MovieNumberSourceFilter>(
            label: l10n.widgetMovieFilterNumberSourceTitle,
            keyPrefix: 'smart-playlist-number-source',
            options: MovieNumberSourceFilter.values,
            selected: _draft.numberSource,
            labelBuilder: (v) => v == MovieNumberSourceFilter.all
                ? l10n.sharedInteractionUnlimited
                : v.labelWith(l10n),
            keySuffixBuilder: (v) => v.name,
            onSelected: (v) => _updateDraft(_draft.copyWith(numberSource: v)),
          ),
        ],
      ),
    );
  }

  Widget _buildSortCard(
    BuildContext context,
    AppLocalizations l10n, {
    required bool statsEnabled,
  }) {
    final spacing = context.appSpacing;
    return AppContentCard(
      key: const Key('smart-playlist-sort-card'),
      title: l10n.smartPlaylistSortTitle,
      headerBottomSpacing: spacing.md,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: spacing.md,
        children: [
          _SingleChoiceChipRow<PlaylistSortField>(
            label: l10n.smartPlaylistSortFieldTitle,
            keyPrefix: 'smart-playlist-sort-field',
            options: visiblePlaylistSortFields(statsEnabled: statsEnabled),
            selected: _draft.sortField,
            labelBuilder: (field) => field.label(l10n),
            keySuffixBuilder: (field) => field.name,
            onSelected: (field) =>
                _updateDraft(_draft.copyWith(sortField: field)),
          ),
          _SingleChoiceChipRow<SortDirection>(
            label: l10n.smartPlaylistSortDirectionTitle,
            keyPrefix: 'smart-playlist-sort-direction',
            options: SortDirection.values,
            selected: _draft.sortDirection,
            labelBuilder: (direction) => direction.label(l10n),
            keySuffixBuilder: (direction) => direction.name,
            onSelected: (direction) =>
                _updateDraft(_draft.copyWith(sortDirection: direction)),
          ),
        ],
      ),
    );
  }

  Widget? _buildMatchToggle({
    required TagMatchMode mode,
    required int selectedCount,
    required String buttonKeyPrefix,
    required ValueChanged<TagMatchMode> onChanged,
  }) {
    if (selectedCount < 2) return null;
    return AppTagMatchModeToggle(
      matchMode: mode,
      onChanged: onChanged,
      buttonKeyPrefix: buttonKeyPrefix,
    );
  }
}

class _SingleChoiceChipRow<T> extends StatelessWidget {
  const _SingleChoiceChipRow({
    required this.label,
    required this.keyPrefix,
    required this.options,
    required this.selected,
    required this.labelBuilder,
    required this.keySuffixBuilder,
    required this.onSelected,
  });

  final String label;
  final String keyPrefix;
  final List<T> options;
  final T selected;
  final String Function(T value) labelBuilder;
  final String Function(T value) keySuffixBuilder;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: spacing.xs,
      children: [
        Text(label, style: context.appText.captionMid),
        Wrap(
          spacing: spacing.xs,
          runSpacing: spacing.xs,
          children: [
            for (final option in options)
              AppFilterChip(
                key: Key('$keyPrefix-${keySuffixBuilder(option)}'),
                label: labelBuilder(option),
                selected: selected == option,
                selectionStyle: AppFilterChipSelectionStyle.accent,
                onPressed: () => onSelected(option),
              ),
          ],
        ),
      ],
    );
  }
}
