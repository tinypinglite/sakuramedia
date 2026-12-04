import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/search/providers/image_search_provider.dart';
import 'package:sakuramedia/features/search/widgets/image_search_file_picker.dart';
import 'package:sakuramedia/features/search/widgets/image_search_launcher.dart';
import 'package:sakuramedia/features/activity/providers/server_capabilities_provider.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_icon_button.dart';
import 'package:sakuramedia/widgets/base/feedback/app_toast.dart';
import 'package:sakuramedia/widgets/base/forms/app_text_field.dart';
import 'package:sakuramedia/widgets/base/l10n/app_l10n.dart';
import 'package:sakuramedia/widgets/shell/desktop/app_top_bar_glass_search_field.dart';

/// 桌面顶栏搜索框与图搜入口；Cmd/Ctrl+K 聚焦，ESC 清空并失焦。
class TopBarSearchActions extends ConsumerStatefulWidget {
  const TopBarSearchActions({
    super.key,
    required this.currentPath,
    this.glass = false,
  });

  final String currentPath;
  final bool glass;

  @override
  ConsumerState<TopBarSearchActions> createState() =>
      _TopBarSearchActionsState();
}

class _TopBarSearchActionsState extends ConsumerState<TopBarSearchActions> {
  static const double _fieldWidth = 300;
  static const double _compactSearchFieldVerticalPadding = 10;

  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode(debugLabel: 'topbar-search');

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_handleGlobalShortcut);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleGlobalShortcut);
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  bool _handleGlobalShortcut(KeyEvent event) {
    if (event is! KeyDownEvent || event.logicalKey != LogicalKeyboardKey.keyK) {
      return false;
    }
    final keyboard = HardwareKeyboard.instance;
    if (!keyboard.isMetaPressed && !keyboard.isControlPressed) {
      return false;
    }
    _focusNode.requestFocus();
    _controller.selection = TextSelection.collapsed(
      offset: _controller.text.length,
    );
    return true;
  }

  void _clearAndUnfocus() {
    _controller.clear();
    _focusNode.unfocus();
  }

  void _submit() {
    final query = _controller.text.trim();
    if (query.isEmpty) return;
    context.push(AppPaths.search(query: query), extra: widget.currentPath);
  }

  void _openTextImageSearch() {
    context.push(
      AppPaths.imageSearch(mode: ImageSearchInputKind.text.name),
      extra: widget.currentPath,
    );
  }

  void _openImageSearchGuide() {
    context.push(AppPaths.imageSearch(), extra: widget.currentPath);
  }

  Future<void> _pickAndOpenImageSearch() async {
    final l10n = appL10n(context);
    try {
      final pickedFile = await pickImageSearchFile(l10n: l10n);
      if (pickedFile == null || !mounted) return;
      final draftId = saveImageSearchDraft(
        context,
        fileName: pickedFile.fileName,
        bytes: pickedFile.bytes,
        mimeType: pickedFile.mimeType,
      );
      context.push(
        AppPaths.imageSearch(draftId: draftId),
        extra: widget.currentPath,
      );
    } on ImageSearchFilePickerException catch (error) {
      if (mounted) showToast(error.message, tone: AppToastTone.error);
    } catch (_) {
      if (mounted) {
        showToast(l10n.shellImagePickFailed, tone: AppToastTone.error);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = appL10n(context);
    final imageSearchEnabled = ref.watch(imageSearchEnabledProvider);
    final searchField = widget.glass
        ? AppTopBarGlassSearchField(
            controller: _controller,
            focusNode: _focusNode,
            hintText: l10n.shellSearchHintExample,
            onSubmitted: (_) => _submit(),
            onImageSearchTap: imageSearchEnabled
                ? _pickAndOpenImageSearch
                : _openImageSearchGuide,
            onTextImageSearchTap: imageSearchEnabled
                ? _openTextImageSearch
                : null,
          )
        : AppTextField(
            controller: _controller,
            focusNode: _focusNode,
            hintText: l10n.shellSearchHintExample,
            textInputAction: TextInputAction.search,
            onFieldSubmitted: (_) => _submit(),
            tightSuffix: true,
            contentPadding: EdgeInsets.symmetric(
              horizontal: context.appFormTokens.fieldHorizontalPadding,
              vertical: _compactSearchFieldVerticalPadding,
            ),
            borderRadius: context.appRadius.xsBorder,
            suffix: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (imageSearchEnabled)
                  AppIconButton(
                    tooltip: l10n.widgetSearchTextImageTooltip,
                    semanticLabel: l10n.widgetSearchTextImageTooltip,
                    iconColor: context.appTextPalette.primary,
                    icon: const Icon(Icons.text_fields_rounded),
                    onPressed: _openTextImageSearch,
                  ),
                AppIconButton(
                  tooltip: l10n.widgetSearchImageSearchTooltip,
                  semanticLabel: l10n.widgetSearchImageSearchTooltip,
                  iconColor: context.appTextPalette.primary,
                  icon: const Icon(Icons.image_search_outlined),
                  onPressed: imageSearchEnabled
                      ? _pickAndOpenImageSearch
                      : _openImageSearchGuide,
                ),
              ],
            ),
          );

    return SizedBox(
      width: _fieldWidth,
      child: CallbackShortcuts(
        bindings: <ShortcutActivator, VoidCallback>{
          const SingleActivator(LogicalKeyboardKey.escape): _clearAndUnfocus,
        },
        child: searchField,
      ),
    );
  }
}
