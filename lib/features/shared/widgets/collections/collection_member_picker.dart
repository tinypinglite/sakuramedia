import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/core/network/paginated_response_dto.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/forms/app_picker_header.dart';
import 'package:sakuramedia/widgets/base/forms/app_picker_layout.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_paged_load_more_footer.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_paged_load_more_scope.dart';
import 'package:sakuramedia/widgets/base/overlays/app_adaptive_modal.dart';

const int collectionMemberPickerPageSize = 24;
const Duration _pickerSearchDebounce = Duration(milliseconds: 300);

/// 合集详情内“往合集里挑成员”的共享状态与页面骨架。
///
/// 各业务域只提供查询页、成员 id、行渲染、空态和增删持久化；分页、搜索防抖、
/// 只看未加入、乐观回滚和弹窗/抽屉布局由这里统一。
mixin CollectionMemberPickerStateMixin<W extends ConsumerStatefulWidget, T>
    on ConsumerState<W> {
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _searchController = TextEditingController();
  final List<T> _items = <T>[];
  late final Set<int> _memberIds;
  final Set<int> _updatingIds = <int>{};

  Timer? _searchTimer;
  bool _isLoading = true;
  bool _isLoadingMore = false;
  bool pickerOnlyUnadded = true;
  String pickerKeyword = '';
  int _nextOffset = 0;
  int _total = 0;
  String? _errorMessage;
  String? _loadMoreErrorMessage;
  int _requestSeq = 0;

  String get pickerKeyPrefix;
  String get pickerSearchHint;
  String get pickerOnlyUnaddedLabel;
  String get pickerLoadErrorFallback;
  Set<int> get pickerInitialMemberIds;
  List<T> get pickerPlaceholders;

  Future<PaginatedResponseDto<T>> fetchPickerPage(int page);
  int pickerIdOf(T item);
  Widget buildPickerOption(BuildContext context, T item);
  Widget buildPickerEmptyState(BuildContext context);
  String pickerCountLabel(int selectedCount, int total);
  String pickerMembershipErrorFallback(bool isMember);
  String pickerMembershipSuccessToast(bool isMember);
  Future<void> persistPickerMembership(T item, bool isMember);

  Key pickerKey(String suffix) => Key('$pickerKeyPrefix-$suffix');

  bool get _hasMore => _nextOffset < _total;

  bool get _isDrawer => AppAdaptiveModalShellScope.maybeIsDrawer(context);

  @override
  void initState() {
    super.initState();
    _memberIds = <int>{...pickerInitialMemberIds};
    reloadPickerItems();
  }

  @override
  void dispose() {
    _searchTimer?.cancel();
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  String _loadErrorText(Object error) => apiErrorMessage(
    error,
    fallback: pickerLoadErrorFallback,
    l10n: AppLocalizations.of(context),
  );

  void _setMember(int id, bool isMember) {
    if (isMember) {
      _memberIds.add(id);
    } else {
      _memberIds.remove(id);
    }
  }

  Future<void> reloadPickerItems() async {
    final seq = ++_requestSeq;
    setState(() {
      _isLoading = true;
      _isLoadingMore = false;
      _errorMessage = null;
      _loadMoreErrorMessage = null;
    });
    try {
      final result = await fetchPickerPage(1);
      if (!mounted || seq != _requestSeq) return;
      setState(() {
        _items
          ..clear()
          ..addAll(result.items);
        _nextOffset = result.items.length;
        _total = result.total;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted || seq != _requestSeq) return;
      setState(() {
        _errorMessage = _loadErrorText(error);
        _isLoading = false;
      });
    }
  }

  Future<void> _loadMore() async {
    if (_isLoading ||
        _isLoadingMore ||
        !_hasMore ||
        _loadMoreErrorMessage != null) {
      return;
    }
    final seq = _requestSeq;
    setState(() => _isLoadingMore = true);
    try {
      // 本地可能已把“刚加入”的行移出列表，按已消费偏移取下一页并跳过页内已消费段，
      // 避免整页错位漏项；服务端继续用 exclude 过滤保证不重复返回已加入项。
      final page = (_nextOffset ~/ collectionMemberPickerPageSize) + 1;
      final skip = _nextOffset % collectionMemberPickerPageSize;
      final result = await fetchPickerPage(page);
      if (!mounted || seq != _requestSeq) return;
      setState(() {
        final loadedIds = _items.map(pickerIdOf).toSet();
        final incoming = result.items
            .skip(skip)
            .where((item) => !loadedIds.contains(pickerIdOf(item)));
        final consumed = math.max(0, result.items.length - skip);
        _items.addAll(incoming);
        _nextOffset += consumed;
        _total = consumed == 0 ? _nextOffset : result.total;
        _loadMoreErrorMessage = null;
      });
    } catch (error) {
      if (mounted && seq == _requestSeq) {
        setState(() {
          final message = _loadErrorText(error);
          if (_items.isEmpty) {
            _errorMessage = message;
          } else {
            _loadMoreErrorMessage = message;
          }
        });
      }
    } finally {
      if (mounted && seq == _requestSeq) {
        setState(() => _isLoadingMore = false);
      }
    }
  }

  void _retryLoadMore() {
    setState(() => _loadMoreErrorMessage = null);
    _loadMore();
  }

  void setPickerOnlyUnadded(bool value) {
    if (value == pickerOnlyUnadded) return;
    setState(() => pickerOnlyUnadded = value);
    reloadPickerItems();
  }

  Widget buildPickerOnlyUnaddedChip(BuildContext context) {
    return AppPickerIosChip(
      key: pickerKey('only-unadded-chip'),
      label: pickerOnlyUnaddedLabel,
      selected: pickerOnlyUnadded,
      onPressed: () => setPickerOnlyUnadded(!pickerOnlyUnadded),
    );
  }

  List<Widget> buildPickerFilterChips(BuildContext context) => <Widget>[
    buildPickerOnlyUnaddedChip(context),
  ];

  Widget buildPickerRow({
    required T item,
    required Widget leading,
    required String title,
    required String subtitle,
  }) {
    final id = pickerIdOf(item);
    return AppPickerIosRow(
      optionKey: pickerKey('option-$id'),
      leading: leading,
      selected: _memberIds.contains(id),
      showCheckmark: true,
      enabled: _updatingIds.isEmpty,
      busy: _updatingIds.contains(id),
      busyKey: pickerKey('updating-$id'),
      onTap: () => _toggleItem(item),
      title: title,
      subtitle: subtitle,
    );
  }

  Future<void> _toggleItem(T item) async {
    if (_updatingIds.isNotEmpty) return;
    final id = pickerIdOf(item);
    final isMember = _memberIds.contains(id);
    setState(() {
      _updatingIds.add(id);
      _setMember(id, !isMember);
    });
    try {
      await persistPickerMembership(item, isMember);
      if (!mounted) return;
      setState(() {
        // 仅未加入视图里“加入即出池”：本地移出同时回退游标和总数，避免下一页错位漏项。
        if (!isMember && pickerOnlyUnadded) {
          _items.removeWhere((candidate) => pickerIdOf(candidate) == id);
          _total = math.max(0, _total - 1);
          _nextOffset = math.max(0, _nextOffset - 1);
        }
      });
      showToast(
        pickerMembershipSuccessToast(isMember),
        tone: AppToastTone.success,
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _setMember(id, isMember));
      showToast(
        apiErrorMessage(
          error,
          fallback: pickerMembershipErrorFallback(isMember),
          l10n: AppLocalizations.of(context),
        ),
        tone: AppToastTone.error,
      );
    } finally {
      if (mounted) {
        setState(() => _updatingIds.remove(id));
      }
    }
  }

  Widget buildPickerScaffold(BuildContext context) {
    final spacing = context.appSpacing;
    final body = _buildPickerBody(context);
    return Column(
      mainAxisSize: _isDrawer ? MainAxisSize.max : MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!_isDrawer) SizedBox(height: spacing.lg),
        AppPickerHeader(
          searchController: _searchController,
          searchFieldKey: pickerKey('search-field'),
          searchHintText: pickerSearchHint,
          clearSearchKey: pickerKey('search-clear'),
          onSearchChanged: _onSearchChanged,
          chips: buildPickerFilterChips(context),
        ),
        SizedBox(height: spacing.lg),
        // 抽屉高度固定，列表占满剩余空间；弹窗按内容收缩。
        _isDrawer ? Expanded(child: body) : body,
      ],
    );
  }

  void _onSearchChanged(String raw) {
    final next = raw.trim();
    _searchTimer?.cancel();
    _searchTimer = Timer(_pickerSearchDebounce, () {
      if (!mounted || next == pickerKeyword) return;
      setState(() => pickerKeyword = next);
      reloadPickerItems();
    });
  }

  Widget _buildPickerBody(BuildContext context) {
    if (_isLoading && _items.isEmpty) {
      return _buildPickerLoading(context, key: pickerKey('loading'));
    }
    if (_errorMessage != null) {
      return AppPickerIosState(
        key: pickerKey('error'),
        message: _errorMessage!,
        onRetry: reloadPickerItems,
      );
    }
    if (_items.isEmpty) {
      if (_hasMore) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _loadMore();
        });
        return _buildPickerLoading(context);
      }
      return buildPickerEmptyState(context);
    }

    final list = AppPagedLoadMoreScope(
      canLoadMore: () =>
          !_isLoading &&
          !_isLoadingMore &&
          _hasMore &&
          _errorMessage == null &&
          _loadMoreErrorMessage == null,
      onLoadMore: _loadMore,
      child: SingleChildScrollView(
        key: pickerKey('list'),
        controller: _scrollController,
        padding: EdgeInsets.only(bottom: context.appSpacing.xs),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppPickerIosSection(
              dividerIndent: 84,
              header: Text(
                pickerCountLabel(_memberIds.length, _total),
                key: pickerKey('count'),
                style: context.appText.captionMuted,
              ),
              children: [
                for (final item in _items) buildPickerOption(context, item),
              ],
            ),
            if (_hasMore || _loadMoreErrorMessage != null)
              AppPagedLoadMoreFooter(
                isLoading: _loadMoreErrorMessage == null,
                errorMessage: _loadMoreErrorMessage,
                onRetry: _retryLoadMore,
              ),
          ],
        ),
      ),
    );
    return _isDrawer
        ? list
        : ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 420),
            child: list,
          );
  }

  Widget _buildPickerLoading(BuildContext context, {Key? key}) {
    return AppSkeletonizer(
      key: key,
      enabled: true,
      child: AppPickerIosSection(
        dividerIndent: 84,
        children: [
          for (final item in pickerPlaceholders)
            buildPickerOption(context, item),
        ],
      ),
    );
  }
}
