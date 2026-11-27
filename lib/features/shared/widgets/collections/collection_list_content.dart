import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/network/api_error_message.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_glass_icon_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_empty_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_error_state.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/forms/app_glass_search_field.dart';
import 'package:sakuramedia/widgets/base/interaction/refresh/app_page_refresh_scope.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_content_card.dart';
import 'package:sakuramedia/widgets/base/layout/grids/app_adaptive_card_wrap.dart';
import 'package:sakuramedia/widgets/base/layout/grids/grid_column_resolver.dart';
import 'package:sakuramedia/widgets/base/layout/scrolling/app_adaptive_refresh_scroll_view.dart';
import 'package:sakuramedia/widgets/base/navigation/app_glass_list_header.dart';
import 'package:sakuramedia/widgets/base/navigation/app_mobile_list_header.dart';

/// 合集列表页的本地化文案组。
class CollectionListCopy {
  const CollectionListCopy({
    required this.title,
    required this.searchHint,
    required this.createLabel,
    required this.emptyMessage,
    required this.noMatchMessage,
    required this.loadErrorMessage,
  });

  final String title;
  final String searchHint;
  final String createLabel;
  final String emptyMessage;
  final String noMatchMessage;
  final String loadErrorMessage;
}

/// 合集列表的共享页面壳：搜索、桌面/移动顶栏、加载/错误/空态、懒加载网格。
///
/// 数据来源和新建/编辑/删除仍由各业务域提供；本组件只统一视觉和交互骨架。
class CollectionListContent<T> extends StatefulWidget {
  const CollectionListContent({
    super.key,
    required this.mobile,
    required this.copy,
    required this.collections,
    required this.placeholders,
    required this.nameOf,
    required this.cardBuilder,
    required this.onRefresh,
    required this.onCreate,
  });

  final bool mobile;
  final CollectionListCopy copy;
  final AsyncValue<List<T>> collections;
  final List<T> placeholders;
  final String Function(T collection) nameOf;
  final Widget Function(BuildContext context, T collection) cardBuilder;
  final Future<void> Function() onRefresh;
  final Future<void> Function(BuildContext context) onCreate;

  @override
  State<CollectionListContent<T>> createState() =>
      _CollectionListContentState<T>();
}

class _CollectionListContentState<T> extends State<CollectionListContent<T>> {
  final _searchController = TextEditingController();
  String _keyword = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  bool get _isLoading =>
      widget.collections.isLoading && widget.collections.value == null;

  Widget _buildSearchField() => AppGlassSearchField(
    controller: _searchController,
    hintText: widget.copy.searchHint,
    onChanged: (value) => setState(() => _keyword = value.trim().toLowerCase()),
  );

  @override
  Widget build(BuildContext context) {
    final allCollections = _isLoading
        ? widget.placeholders
        : (widget.collections.value ?? <T>[]);
    final visibleCollections = _keyword.isEmpty
        ? allCollections
        : allCollections
              .where(
                (collection) =>
                    widget.nameOf(collection).toLowerCase().contains(_keyword),
              )
              .toList();
    final slivers = _buildSlivers(
      context,
      allCollections: allCollections,
      visibleCollections: visibleCollections,
    );
    final scrollView = widget.mobile
        ? AppAdaptiveRefreshScrollView(
            onRefresh: widget.onRefresh,
            slivers: slivers,
          )
        : CustomScrollView(slivers: slivers);
    final page = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.mobile)
          _buildMobileHeader(context)
        else
          _buildDesktopHeader(context),
        Expanded(
          child: AppSkeletonizer(enabled: _isLoading, child: scrollView),
        ),
      ],
    );
    return widget.mobile
        ? page
        : AppPageRefreshScope(onRefresh: widget.onRefresh, child: page);
  }

  Widget _buildDesktopHeader(BuildContext context) {
    final spacing = context.appSpacing;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(widget.copy.title, style: context.appText.title),
        SizedBox(height: spacing.sm),
        AppGlassListHeader(
          leading: SizedBox(width: 320, child: _buildSearchField()),
          trailing: AppGlassHeaderGroup(
            children: [
              AppGlassHeaderButton(
                icon: Icons.add_rounded,
                label: widget.copy.createLabel,
                onTap: () => widget.onCreate(context),
              ),
            ],
          ),
        ),
        SizedBox(height: spacing.lg),
      ],
    );
  }

  Widget _buildMobileHeader(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(top: context.appSpacing.sm),
      child: AppMobileListHeader(
        leading: _buildSearchField(),
        actions: [
          AppGlassIconButton(
            tooltip: widget.copy.createLabel,
            icon: Icons.add_rounded,
            onPressed: () => widget.onCreate(context),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildSlivers(
    BuildContext context, {
    required List<T> allCollections,
    required List<T> visibleCollections,
  }) {
    final l10n = AppLocalizations.of(context);
    final error = widget.collections.error;
    if (!_isLoading && error != null && allCollections.isEmpty) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: AppErrorState(
            title: widget.copy.loadErrorMessage,
            message: apiErrorMessage(
              error,
              fallback: widget.copy.loadErrorMessage,
              l10n: l10n,
            ),
            onRetry: widget.onRefresh,
          ),
        ),
      ];
    }
    if (allCollections.isEmpty) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: AppEmptyState(message: widget.copy.emptyMessage),
        ),
      ];
    }
    if (visibleCollections.isEmpty) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: AppEmptyState(message: widget.copy.noMatchMessage),
        ),
      ];
    }
    final spacing = context.appSpacing;
    return [
      SliverPadding(
        padding: EdgeInsets.only(
          top: widget.mobile ? spacing.md : 0,
          bottom: widget.mobile ? spacing.md : spacing.lg,
        ),
        sliver: AppAdaptiveCardWrapSliver<T>(
          items: visibleCollections,
          orientation: AppCardGridOrientation.landscape,
          itemBuilder: (context, collection, _) =>
              widget.cardBuilder(context, collection),
        ),
      ),
    ];
  }
}

enum CollectionHintBoxVariant { empty, error }

/// 合集横滑区的轻量提示条：用于空态与加载失败的文案占位。
class CollectionHintBox extends StatelessWidget {
  const CollectionHintBox({
    super.key,
    required this.message,
    this.variant = CollectionHintBoxVariant.empty,
    this.onRetry,
  }) : assert(
         variant == CollectionHintBoxVariant.empty || onRetry != null,
         'error variant 必须提供 onRetry',
       );

  /// 加载失败提示：始终带重试动作，和普通空态区分。
  const CollectionHintBox.error({
    super.key,
    required this.message,
    required this.onRetry,
  }) : variant = CollectionHintBoxVariant.error;

  final String message;
  final CollectionHintBoxVariant variant;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final isError = variant == CollectionHintBoxVariant.error;
    return AppContentCard(
      padding: EdgeInsets.all(context.appSpacing.md),
      borderRadius: context.appRadius.mdBorder,
      backgroundColor: isError ? context.appColors.errorSurface : null,
      child: isError
          ? AppErrorState.inline(message: message, onRetry: onRetry)
          : Text(message, style: context.appText.caption),
    );
  }
}

/// 合集详情页的多选顶栏：桌面内联批量动作，移动端只留退出 / 计数 / 全选。
class CollectionSelectionHeader extends StatelessWidget {
  const CollectionSelectionHeader({
    super.key,
    required this.mobile,
    required this.selectionLabel,
    required this.toggleAllLabel,
    required this.onToggleAll,
    required this.onExitSelection,
    required this.actions,
  });

  final bool mobile;
  final String selectionLabel;
  final String toggleAllLabel;
  final VoidCallback onToggleAll;
  final VoidCallback onExitSelection;
  final List<AppGlassSelectionAction> actions;

  @override
  Widget build(BuildContext context) {
    if (mobile) {
      return AppMobileSelectionHeader(
        selectionLabel: selectionLabel,
        onExitSelection: onExitSelection,
        selectAllTooltip: toggleAllLabel,
        onToggleAll: onToggleAll,
      );
    }
    return AppGlassSelectionHeader(
      selectionLabel: selectionLabel,
      selectAllLabel: toggleAllLabel,
      onToggleAll: onToggleAll,
      actions: actions,
      onExitSelection: onExitSelection,
    );
  }
}
