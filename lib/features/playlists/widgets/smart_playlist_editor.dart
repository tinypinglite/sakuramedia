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
import 'package:sakuramedia/features/playlists/widgets/smart_playlist_option_pickers.dart';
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
  final Map<int, String> _seriesNameById = {};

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
    if (_draft.seriesIds.isNotEmpty) {
      _loadSeries(_draft.seriesIds);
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

  Future<void> _loadSeries(List<int> seriesIds) async {
    try {
      final items = await ref
          .read(moviesApiProvider)
          .getMovieSeries(ids: seriesIds);
      if (!mounted) return;
      setState(() {
        for (final item in items) {
          _seriesNameById[item.seriesId] = item.name;
        }
      });
    } catch (_) {
      // 系列名称加载失败时保留 series_ids，保存不会丢条件。
    }
  }

  Future<void> _pickExcludeTags() async {
    final included = ref
        .read(tagSelectionProvider(_tagSelectionScope))
        .selectedTagIds
        .toSet();
    final picked = await showSmartExcludeTagPickerSheet(
      context,
      tagsApi: ref.read(tagsApiProvider),
      existingExcludeTagIds: _draft.excludeTagIds.toSet(),
      includedTagIds: included,
    );
    if (!mounted || picked == null || picked.isEmpty) return;
    final nextIds = [..._draft.excludeTagIds];
    for (final tag in picked) {
      if (!nextIds.contains(tag.tagId) && !included.contains(tag.tagId)) {
        nextIds.add(tag.tagId);
      }
    }
    _updateDraft(_draft.copyWith(excludeTagIds: nextIds));
  }

  void _removeExcludeTag(int tagId) {
    _updateDraft(
      _draft.copyWith(
        excludeTagIds: [
          for (final id in _draft.excludeTagIds)
            if (id != tagId) id,
        ],
      ),
    );
  }

  Future<void> _pickMakers() async {
    final picked = await showSmartMakerPickerSheet(
      context,
      moviesApi: ref.read(moviesApiProvider),
      existingMakerNames: _draft.makerNames.toSet(),
    );
    if (!mounted || picked == null || picked.isEmpty) return;
    final nextNames = [..._draft.makerNames];
    for (final name in picked) {
      if (!nextNames.contains(name)) nextNames.add(name);
    }
    _updateDraft(_draft.copyWith(makerNames: nextNames));
  }

  void _removeMaker(String name) {
    _updateDraft(
      _draft.copyWith(
        makerNames: [
          for (final item in _draft.makerNames)
            if (item != name) item,
        ],
      ),
    );
  }

  Future<void> _pickSeries() async {
    final picked = await showSmartSeriesPickerSheet(
      context,
      moviesApi: ref.read(moviesApiProvider),
      existingSeriesIds: _draft.seriesIds.toSet(),
    );
    if (!mounted || picked == null || picked.isEmpty) return;
    final nextIds = [..._draft.seriesIds];
    setState(() {
      for (final item in picked) {
        if (!nextIds.contains(item.seriesId)) nextIds.add(item.seriesId);
        _seriesNameById[item.seriesId] = item.name;
      }
      _draft = _draft.copyWith(seriesIds: nextIds);
    });
  }

  void _removeSeries(int seriesId) {
    setState(() {
      _seriesNameById.remove(seriesId);
      _draft = _draft.copyWith(
        seriesIds: [
          for (final id in _draft.seriesIds)
            if (id != seriesId) id,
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
    ref.listen(tagSelectionProvider(_tagSelectionScope), (previous, next) {
      if (_draft.excludeTagIds.isEmpty) return;
      final included = next.selectedTagIds.toSet();
      if (_draft.excludeTagIds.any(included.contains)) {
        _updateDraft(
          _draft.copyWith(
            excludeTagIds: [
              for (final id in _draft.excludeTagIds)
                if (!included.contains(id)) id,
            ],
          ),
        );
      }
    });
    return AppBottomFormSheet(
      key: const Key('smart-playlist-editor-form'),
      formKey: _formKey,
      title: _isEditing
          ? l10n.smartPlaylistEditTitle
          : l10n.smartPlaylistCreateTitle,
      body: _buildBody(context, l10n),
      submitLabel: _isEditing ? l10n.commonSave : l10n.playlistCreateAction,
      isSubmitting: _isSubmitting,
      onSubmit: _submit,
    );
  }

  Widget _buildBody(BuildContext context, AppLocalizations l10n) {
    final spacing = context.appSpacing;
    final statsEnabled = ref.watch(statsFeaturesEnabledProvider);
    final allTags = ref.watch(tagSelectionProvider(_tagSelectionScope)).allTags;
    final tagNameById = <int, String>{
      for (final tag in allTags) tag.tagId: tag.name,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: spacing.lg,
      children: [
        if (_errorMessage != null)
          Text(_errorMessage!, style: context.appText.captionError),
        _buildBasicsCard(context, l10n),
        _buildActorsCard(context, l10n),
        _buildMultiChoiceCard<MovieStatusFilter>(
          context,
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
          onMatchChanged: (v) => _updateDraft(_draft.copyWith(statusMatch: v)),
        ),
        _buildMultiChoiceCard<MovieWatchStatusFilter>(
          context,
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
          onMatchChanged: (v) => _updateDraft(_draft.copyWith(watchMatch: v)),
        ),
        _buildTimeCard(context, l10n),
        _buildMultiChoiceCard<PlaylistResolutionFilter>(
          context,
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
        _buildTagsCard(context, l10n, tagNameById),
        AppContentCard(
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
      title: l10n.smartPlaylistBasicInfoTitle,
      headerBottomSpacing: spacing.md,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: spacing.sm,
        children: [
          AppTextField(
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
      title: l10n.smartPlaylistActorsTitle,
      headerTrailing: _buildMatchToggle(
        mode: _draft.actorMatch,
        selectedCount: _draft.actorIds.length,
        onChanged: (v) => _updateDraft(_draft.copyWith(actorMatch: v)),
      ),
      headerBottomSpacing: spacing.md,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: spacing.md,
        children: [
          Column(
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
                          onTap: _isSubmitting
                              ? null
                              : () => _removeActor(actorId),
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
                label: l10n.smartPlaylistAddActorsAction,
                icon: const Icon(Icons.person_add_alt_1_rounded),
                emphasis: AppTextButtonEmphasis.accent,
                size: AppTextButtonSize.xSmall,
                onPressed: _isSubmitting ? null : _pickActors,
              ),
            ],
          ),
          Divider(height: 1, color: context.appColors.divider),
          _SingleChoiceChipRow<PlaylistActorSubscriptionFilter>(
            label: l10n.smartPlaylistActorSubscriptionTitle,
            keyPrefix: 'smart-playlist-actor-subscription',
            options: PlaylistActorSubscriptionFilter.values,
            selected: _draft.actorSubscription,
            labelBuilder: (v) => v.labelWith(l10n),
            keySuffixBuilder: (v) => v.name,
            onSelected: (v) =>
                _updateDraft(_draft.copyWith(actorSubscription: v)),
          ),
          _MultiChoiceChipRow<PlaylistActorCountFilter>(
            label: l10n.smartPlaylistActorCountTitle,
            keyPrefix: 'smart-playlist-actor-count',
            options: PlaylistActorCountFilter.values,
            selected: _draft.actorCounts,
            labelBuilder: (v) => v.labelWith(l10n),
            optionKeyBuilder: (v) => v.name,
            onToggle: (v) => _updateDraft(
              _draft.copyWith(actorCounts: _toggledSet(_draft.actorCounts, v)),
            ),
            onClear: () => _updateDraft(_draft.copyWith(actorCounts: const {})),
          ),
        ],
      ),
    );
  }

  Widget _buildTimeCard(BuildContext context, AppLocalizations l10n) {
    final spacing = context.appSpacing;
    return AppContentCard(
      title: l10n.smartPlaylistTimeSectionTitle,
      headerBottomSpacing: spacing.md,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: spacing.md,
        children: [
          _SingleChoiceChipRow<int?>(
            label: l10n.smartPlaylistReleaseRecentTitle,
            keyPrefix: 'smart-playlist-release-recent',
            options: const <int?>[null, ...smartPlaylistRecentDayOptions],
            selected: _draft.releaseRecentDays,
            labelBuilder: (days) => days == null
                ? l10n.sharedInteractionUnlimited
                : l10n.smartPlaylistRecentDaysOption(days),
            keySuffixBuilder: (days) => days?.toString() ?? 'all',
            onSelected: (days) => _updateDraft(
              _draft.copyWith(
                releaseRecentDays: days,
                years: days != null ? const <int>{} : null,
              ),
            ),
          ),
          _MultiChoiceChipRow<int>(
            label: l10n.widgetMovieFilterYearTitle,
            keyPrefix: 'smart-playlist-year',
            options: [
              for (final option in buildDefaultMovieFilterYearOptions())
                option.year,
            ],
            selected: _draft.years,
            labelBuilder: (v) => '$v',
            onToggle: (v) => _updateDraft(
              _draft.copyWith(
                years: _toggledSet(_draft.years, v),
                releaseRecentDays: null,
              ),
            ),
            onClear: () => _updateDraft(_draft.copyWith(years: const {})),
          ),
          Divider(height: 1, color: context.appColors.divider),
          _SingleChoiceChipRow<int?>(
            label: l10n.smartPlaylistAddedRecentTitle,
            keyPrefix: 'smart-playlist-added-recent',
            options: const <int?>[null, ...smartPlaylistRecentDayOptions],
            selected: _draft.addedRecentDays,
            labelBuilder: (days) => days == null
                ? l10n.sharedInteractionUnlimited
                : l10n.smartPlaylistRecentDaysOption(days),
            keySuffixBuilder: (days) => days?.toString() ?? 'all',
            onSelected: (days) =>
                _updateDraft(_draft.copyWith(addedRecentDays: days)),
          ),
        ],
      ),
    );
  }

  Widget _buildTagsCard(
    BuildContext context,
    AppLocalizations l10n,
    Map<int, String> tagNameById,
  ) {
    final spacing = context.appSpacing;
    return AppContentCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: spacing.md,
        children: [
          TagFilterSection(
            scope: _tagSelectionScope,
            selectionStyle: AppFilterChipSelectionStyle.accent,
          ),
          Divider(height: 1, color: context.appColors.divider),
          _RemovablePillPickerRow<int>(
            label: l10n.smartPlaylistExcludeTagsTitle,
            items: _draft.excludeTagIds,
            itemLabelBuilder: (id) => tagNameById[id] ?? '#$id',
            itemKeyBuilder: (id) => Key('smart-playlist-exclude-tag-chip-$id'),
            pillTone: AppPillTone.error,
            actionLabel: l10n.smartPlaylistExcludeTagsAction,
            actionIcon: const Icon(Icons.block_rounded),
            enabled: !_isSubmitting,
            onRemove: _removeExcludeTag,
            onAdd: _pickExcludeTags,
          ),
        ],
      ),
    );
  }

  Widget _buildMultiChoiceCard<T>(
    BuildContext context, {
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
    ValueChanged<TagMatchMode>? onMatchChanged,
  }) {
    final spacing = context.appSpacing;
    final chips = _MultiChoiceChipsWrap<T>(
      keyPrefix: keyPrefix,
      options: options,
      selected: selected,
      labelBuilder: labelBuilder,
      optionKeyBuilder: optionKeyBuilder,
      enabled: enabled,
      onToggle: onToggle,
      onClear: onClear,
    );

    return AppContentCard(
      title: title,
      headerTrailing: matchMode != null && onMatchChanged != null
          ? _buildMatchToggle(
              mode: matchMode,
              selectedCount: selected.length,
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
      title: l10n.smartPlaylistTypeSectionTitle,
      headerBottomSpacing: spacing.md,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: spacing.md,
        children: [
          _SingleChoiceChipRow<MovieSubtitleStatusFilter>(
            label: l10n.movieFilterSubtitleStatusTitle,
            keyPrefix: 'smart-playlist-subtitle-status',
            options: MovieSubtitleStatusFilter.values,
            selected: _draft.subtitleStatus,
            labelBuilder: (v) => v == MovieSubtitleStatusFilter.all
                ? l10n.sharedInteractionUnlimited
                : v.labelWith(l10n),
            keySuffixBuilder: (v) => v.name,
            onSelected: (v) => _updateDraft(_draft.copyWith(subtitleStatus: v)),
          ),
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
          Divider(height: 1, color: context.appColors.divider),
          _RemovablePillPickerRow<String>(
            label: l10n.smartPlaylistMakersTitle,
            items: _draft.makerNames,
            itemLabelBuilder: (name) => name,
            actionLabel: l10n.smartPlaylistAddMakersAction,
            actionIcon: const Icon(Icons.apartment_rounded),
            enabled: !_isSubmitting,
            onRemove: _removeMaker,
            onAdd: _pickMakers,
          ),
          _RemovablePillPickerRow<int>(
            label: l10n.smartPlaylistSeriesTitle,
            items: _draft.seriesIds,
            itemLabelBuilder: (id) => _seriesNameById[id] ?? '#$id',
            itemKeyBuilder: (id) => Key('smart-playlist-series-chip-$id'),
            actionLabel: l10n.smartPlaylistAddSeriesAction,
            actionIcon: const Icon(Icons.collections_bookmark_outlined),
            enabled: !_isSubmitting,
            onRemove: _removeSeries,
            onAdd: _pickSeries,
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
    required ValueChanged<TagMatchMode> onChanged,
  }) {
    if (selectedCount < 2) return null;
    return AppTagMatchModeToggle(matchMode: mode, onChanged: onChanged);
  }
}

class _MultiChoiceChipsWrap<T> extends StatelessWidget {
  const _MultiChoiceChipsWrap({
    required this.keyPrefix,
    required this.options,
    required this.selected,
    required this.labelBuilder,
    required this.onToggle,
    required this.onClear,
    this.optionKeyBuilder,
    this.enabled = true,
  });

  final String keyPrefix;
  final List<T> options;
  final Set<T> selected;
  final String Function(T value) labelBuilder;
  final String Function(T value)? optionKeyBuilder;
  final bool enabled;
  final ValueChanged<T> onToggle;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    final l10n = AppLocalizations.of(context);
    return Wrap(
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
  }
}

class _MultiChoiceChipRow<T> extends StatelessWidget {
  const _MultiChoiceChipRow({
    required this.label,
    required this.keyPrefix,
    required this.options,
    required this.selected,
    required this.labelBuilder,
    required this.onToggle,
    required this.onClear,
    this.optionKeyBuilder,
  });

  final String label;
  final String keyPrefix;
  final List<T> options;
  final Set<T> selected;
  final String Function(T value) labelBuilder;
  final String Function(T value)? optionKeyBuilder;
  final ValueChanged<T> onToggle;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: spacing.xs,
      children: [
        Text(label, style: context.appText.captionMid),
        _MultiChoiceChipsWrap<T>(
          keyPrefix: keyPrefix,
          options: options,
          selected: selected,
          labelBuilder: labelBuilder,
          optionKeyBuilder: optionKeyBuilder,
          onToggle: onToggle,
          onClear: onClear,
        ),
      ],
    );
  }
}

class _RemovablePillPickerRow<T> extends StatelessWidget {
  const _RemovablePillPickerRow({
    required this.label,
    required this.items,
    required this.itemLabelBuilder,
    required this.actionLabel,
    required this.actionIcon,
    required this.enabled,
    required this.onRemove,
    required this.onAdd,
    this.itemKeyBuilder,
    this.pillTone = AppPillTone.neutral,
  });

  final String label;
  final List<T> items;
  final String Function(T item) itemLabelBuilder;
  final Key Function(T item)? itemKeyBuilder;
  final AppPillTone pillTone;
  final String actionLabel;
  final Widget actionIcon;
  final bool enabled;
  final ValueChanged<T> onRemove;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: spacing.xs,
      children: [
        Text(label, style: context.appText.captionMid),
        if (items.isNotEmpty)
          Wrap(
            spacing: spacing.xs,
            runSpacing: spacing.xs,
            children: [
              for (final item in items)
                AppPillButton(
                  key: itemKeyBuilder?.call(item),
                  label: itemLabelBuilder(item),
                  tone: pillTone,
                  trailing: const Icon(Icons.close_rounded),
                  onTap: enabled ? () => onRemove(item) : null,
                ),
            ],
          ),
        AppTextButton(
          label: actionLabel,
          icon: actionIcon,
          emphasis: AppTextButtonEmphasis.accent,
          size: AppTextButtonSize.xSmall,
          onPressed: enabled ? onAdd : null,
        ),
      ],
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
