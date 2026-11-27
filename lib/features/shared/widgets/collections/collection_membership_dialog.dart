import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_icon_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/forms/app_glass_search_field.dart';
import 'package:sakuramedia/widgets/base/forms/app_picker_layout.dart';
import 'package:sakuramedia/widgets/base/overlays/app_adaptive_modal.dart';
import 'package:sakuramedia/widgets/base/overlays/app_bottom_drawer_scroll_region.dart';

/// 「加入合集」弹层的本地化文案组。
class CollectionMembershipCopy {
  const CollectionMembershipCopy({
    required this.searchHint,
    required this.createLabel,
    required this.emptyMessage,
    required this.noMatchMessage,
    required this.loadErrorFallback,
    required this.addErrorFallback,
    required this.removeErrorFallback,
  });

  final String searchHint;
  final String createLabel;
  final String emptyMessage;
  final String noMatchMessage;
  final String loadErrorFallback;
  final String addErrorFallback;
  final String removeErrorFallback;
}

/// 单条内容“加入合集”的状态与展示适配。
///
/// 各业务域只提供数据源、展示适配和成员增删动作；搜索、勾选、乐观回滚和弹层形态由共享层统一。
class CollectionMembershipConfig<T> {
  const CollectionMembershipConfig({
    required this.copy,
    required this.loadCollections,
    required this.loadSelectedIds,
    required this.add,
    required this.remove,
    required this.createCollection,
    required this.idOf,
    required this.nameOf,
    this.trailingTextOf,
    this.blockWhileUpdating = true,
  });

  final CollectionMembershipCopy copy;
  final Future<List<T>> Function(WidgetRef ref) loadCollections;
  final Future<Set<int>> Function(WidgetRef ref) loadSelectedIds;
  final Future<void> Function(WidgetRef ref, int collectionId) add;
  final Future<void> Function(WidgetRef ref, int collectionId) remove;
  final Future<T?> Function(BuildContext context, WidgetRef ref)
  createCollection;
  final int Function(T collection) idOf;
  final String Function(T collection) nameOf;
  final String? Function(T collection)? trailingTextOf;

  /// 有更新请求进行中时是否阻塞整个列表。默认串行；关闭后仅禁用正在更新的行。
  final bool blockWhileUpdating;
}

Future<void> showCollectionMembershipDialog<T>({
  required BuildContext context,
  required CollectionMembershipConfig<T> config,
  AppAdaptiveModalVariant variant = AppAdaptiveModalVariant.auto,
}) async {
  await showAppAdaptiveModal<void>(
    context: context,
    variant: variant,
    desktopWidth: context.appComponentTokens.playlistDialogWidth,
    mobileMaxHeightFactor: 0.7,
    showDesktopCloseButton: true,
    builder: (_) => CollectionMembershipDialog<T>(config: config),
  );
}

class CollectionMembershipDialog<T> extends ConsumerStatefulWidget {
  const CollectionMembershipDialog({super.key, required this.config});

  final CollectionMembershipConfig<T> config;

  @override
  ConsumerState<CollectionMembershipDialog<T>> createState() =>
      _CollectionMembershipDialogState<T>();
}

class _CollectionMembershipDialogState<T>
    extends ConsumerState<CollectionMembershipDialog<T>> {
  List<T> _collections = <T>[];
  final Set<int> _selectedIds = <int>{};
  final Set<int> _updatingIds = <int>{};
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  String _keyword = '';
  bool _isSearchExpanded = false;
  bool _isLoading = true;
  String? _errorMessage;

  CollectionMembershipConfig<T> get _config => widget.config;

  bool get _isDrawer => AppAdaptiveModalShellScope.maybeIsDrawer(context);

  bool get _blocksInput =>
      _config.blockWhileUpdating && _updatingIds.isNotEmpty;

  List<T> get _visibleCollections {
    if (_keyword.isEmpty) {
      return _collections;
    }
    return _collections
        .where(
          (collection) =>
              _config.nameOf(collection).toLowerCase().contains(_keyword),
        )
        .toList();
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  Future<void> _load({bool showLoading = false}) async {
    if (showLoading && mounted) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }
    try {
      final collectionsFuture = _config.loadCollections(ref);
      final selectedFuture = _config.loadSelectedIds(ref);
      final collections = await collectionsFuture;
      final selectedIds = await selectedFuture;
      if (!mounted) {
        return;
      }
      setState(() {
        _collections = collections;
        _selectedIds
          ..clear()
          ..addAll(selectedIds);
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      final l10n = AppLocalizations.of(context);
      setState(() {
        _errorMessage = apiErrorMessage(
          error,
          fallback: _config.copy.loadErrorFallback,
          l10n: l10n,
        );
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    return AbsorbPointer(
      absorbing: _blocksInput,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!_isDrawer) SizedBox(height: spacing.lg),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: spacing.lg),
            child: _buildSearchRow(context),
          ),
          SizedBox(height: spacing.sm),
          AppPickerListFrame(
            isDrawer: _isDrawer,
            fillHeight: false,
            child: _buildList(context),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchRow(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spacing = context.appSpacing;
    final accent = Theme.of(context).colorScheme.primary;
    final expanded = _isSearchExpanded;
    return Row(
      children: [
        Expanded(
          child: expanded
              ? AppGlassSearchField(
                  controller: _searchController,
                  hintText: _config.copy.searchHint,
                  focusNode: _searchFocusNode,
                  onChanged: (value) =>
                      setState(() => _keyword = value.trim().toLowerCase()),
                )
              : Text(
                  l10n.commonSelectedCount(_selectedIds.length),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.appText.captionMuted,
                ),
        ),
        SizedBox(width: spacing.sm),
        AppIconButton(
          tooltip: expanded
              ? l10n.commonCollapseSearch
              : _config.copy.searchHint,
          semanticLabel: expanded
              ? l10n.commonCollapseSearch
              : _config.copy.searchHint,
          size: AppIconButtonSize.regular,
          iconColor: expanded ? accent : context.appTextPalette.secondary,
          icon: const Icon(Icons.search_rounded),
          onPressed: _toggleSearch,
        ),
        SizedBox(width: spacing.xs),
        Flexible(
          child: AppPickerIosActionButton(
            label: _config.copy.createLabel,
            icon: const Icon(Icons.add_circle_outline_rounded),
            onPressed: _isLoading || _blocksInput ? null : _createAndAdd,
          ),
        ),
      ],
    );
  }

  Widget _buildList(BuildContext context) {
    final List<Widget> children;
    if (_isLoading) {
      children = const [AppPickerIosState(loading: true)];
    } else if (_errorMessage != null) {
      children = [
        AppPickerIosState(
          message: _errorMessage!,
          onRetry: () => _load(showLoading: true),
        ),
      ];
    } else if (_collections.isEmpty) {
      children = [AppPickerIosState(message: _config.copy.emptyMessage)];
    } else {
      final visibleCollections = _visibleCollections;
      children = visibleCollections.isEmpty
          ? [AppPickerIosState(message: _config.copy.noMatchMessage)]
          : [
              for (final collection in visibleCollections)
                _buildOptionRow(collection),
            ];
    }
    Widget buildList(ScrollController? scrollController) => CustomScrollView(
      controller: scrollController,
      shrinkWrap: true,
      slivers: [
        SliverToBoxAdapter(child: AppPickerIosSection(children: children)),
      ],
    );
    return _isDrawer
        ? AppBottomDrawerScrollRegion(
            builder: (_, controller) => buildList(controller),
          )
        : buildList(null);
  }

  Widget _buildOptionRow(T collection) {
    final id = _config.idOf(collection);
    final isUpdating = _updatingIds.contains(id);
    return AppPickerIosRow(
      selected: _selectedIds.contains(id),
      showCheckmark: true,
      enabled: _config.blockWhileUpdating ? !_blocksInput : !isUpdating,
      busy: isUpdating,
      onTap: () => _toggle(collection),
      title: _config.nameOf(collection),
      trailingText: _config.trailingTextOf?.call(collection),
    );
  }

  void _toggleSearch() {
    if (_isSearchExpanded) {
      _collapseSearch();
      return;
    }
    setState(() => _isSearchExpanded = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _searchFocusNode.requestFocus();
      }
    });
  }

  void _collapseSearch() {
    _searchController.clear();
    _searchFocusNode.unfocus();
    setState(() {
      _isSearchExpanded = false;
      _keyword = '';
    });
  }

  Future<void> _toggle(T collection) async {
    _searchFocusNode.unfocus();
    final l10n = AppLocalizations.of(context);
    final collectionId = _config.idOf(collection);
    final wasSelected = _selectedIds.contains(collectionId);
    setState(() {
      _updatingIds.add(collectionId);
      if (wasSelected) {
        _selectedIds.remove(collectionId);
      } else {
        _selectedIds.add(collectionId);
      }
    });
    try {
      if (wasSelected) {
        await _config.remove(ref, collectionId);
      } else {
        await _config.add(ref, collectionId);
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          if (wasSelected) {
            _selectedIds.add(collectionId);
          } else {
            _selectedIds.remove(collectionId);
          }
        });
      }
      showToast(
        apiErrorMessage(
          error,
          fallback: wasSelected
              ? _config.copy.removeErrorFallback
              : _config.copy.addErrorFallback,
          l10n: l10n,
        ),
        tone: AppToastTone.error,
      );
    } finally {
      if (mounted) {
        setState(() => _updatingIds.remove(collectionId));
      }
    }
  }

  Future<void> _createAndAdd() async {
    _searchFocusNode.unfocus();
    final created = await _config.createCollection(context, ref);
    if (!mounted || created == null) {
      return;
    }
    setState(() {
      _collections = <T>[created, ..._collections];
      _errorMessage = null;
    });
    await _toggle(created);
  }
}
