import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/search/providers/catalog_search_provider.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/actions/app_icon_button.dart';
import 'package:sakuramedia/widgets/base/forms/app_text_field.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_content_card.dart';

class CatalogSearchField extends StatelessWidget {
  const CatalogSearchField({
    super.key,
    this.fieldKey,
    this.searchButtonKey,
    this.imageSearchButtonKey,
    this.textImageSearchButtonKey,
    this.onlineToggleKey,
    required this.controller,
    this.focusNode,
    required this.hintText,
    this.onSubmitted,
    this.onSearchTap,
    this.onImageSearchTap,
    this.onTextImageSearchTap,
    this.showSearchButton = true,
    this.showImageSearchButton = false,
    this.showTextImageSearchButton = false,
    this.showOnlineToggle = false,
    this.isOnlineSearchEnabled = false,
    this.onOnlineSearchToggle,
    this.isSearching = false,
    this.showSearchingIndicator = true,
    this.searchButtonTooltip,
    this.contentPadding,
    this.tightSuffix = false,
    this.borderRadius,
  });

  final Key? fieldKey;
  final Key? searchButtonKey;
  final Key? imageSearchButtonKey;
  final Key? textImageSearchButtonKey;
  final Key? onlineToggleKey;
  final TextEditingController controller;
  final FocusNode? focusNode;
  final String hintText;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback? onSearchTap;
  final VoidCallback? onImageSearchTap;
  final VoidCallback? onTextImageSearchTap;
  final bool showSearchButton;
  final bool showImageSearchButton;
  final bool showTextImageSearchButton;
  final bool showOnlineToggle;
  final bool isOnlineSearchEnabled;
  final ValueChanged<bool>? onOnlineSearchToggle;
  final bool isSearching;
  final bool showSearchingIndicator;
  final String? searchButtonTooltip;
  final EdgeInsetsGeometry? contentPadding;
  final bool tightSuffix;
  final BorderRadius? borderRadius;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final searchTooltip =
        searchButtonTooltip ?? l10n.widgetSearchDefaultTooltip;
    return AppTextField(
      fieldKey: fieldKey,
      controller: controller,
      focusNode: focusNode,
      hintText: hintText,
      textInputAction: TextInputAction.search,
      onFieldSubmitted: onSubmitted,
      contentPadding: contentPadding,
      tightSuffix: tightSuffix,
      borderRadius: borderRadius,
      suffix: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showTextImageSearchButton)
            AppIconButton(
              key: textImageSearchButtonKey,
              tooltip: l10n.widgetSearchTextImageTooltip,
              semanticLabel: l10n.widgetSearchTextImageTooltip,
              iconColor: context.appTextPalette.primary,
              icon: const Icon(Icons.text_fields_rounded),
              onPressed: onTextImageSearchTap,
            ),
          if (showImageSearchButton)
            AppIconButton(
              key: imageSearchButtonKey,
              tooltip: l10n.widgetSearchImageSearchTooltip,
              semanticLabel: l10n.widgetSearchImageSearchTooltip,
              iconColor: context.appTextPalette.primary,
              icon: const Icon(Icons.image_search_outlined),
              onPressed: onImageSearchTap,
            ),
          if (showOnlineToggle)
            AppIconButton(
              key: onlineToggleKey,
              tooltip: l10n.widgetSearchOnlineToggleTooltip,
              semanticLabel: l10n.widgetSearchOnlineToggleTooltip,
              icon: const Icon(Icons.public_rounded),
              isSelected: isOnlineSearchEnabled,
              onPressed: onOnlineSearchToggle == null
                  ? null
                  : () => onOnlineSearchToggle!(!isOnlineSearchEnabled),
            ),
          if (showSearchButton)
            AppIconButton(
              key: searchButtonKey,
              tooltip: searchTooltip,
              semanticLabel: searchTooltip,
              iconColor: context.appTextPalette.primary,
              icon: isSearching && showSearchingIndicator
                  ? SizedBox(
                      width: context.appComponentTokens.iconSizeMd,
                      height: context.appComponentTokens.iconSizeMd,
                      child: const CircularProgressIndicator.adaptive(
                        strokeWidth: 2,
                      ),
                    )
                  : const Icon(Icons.search_rounded),
              onPressed: isSearching ? null : onSearchTap,
            ),
        ],
      ),
    );
  }
}

class CatalogSearchStreamStatusCard extends StatelessWidget {
  const CatalogSearchStreamStatusCard({super.key, required this.status});

  final CatalogSearchStreamStatus status;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;

    return AppContentCard(
      key: const Key('catalog-search-stream-status-card'),
      padding: EdgeInsets.all(spacing.md),
      borderRadius: context.appRadius.mdBorder,
      child: Center(
        child: SizedBox(
          width: double.infinity,
          child: Column(
            key: const Key('catalog-search-stream-status-content'),
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(status.message, style: context.appText.body),
              if (status.progressLabel != null) ...[
                SizedBox(height: spacing.xs),
                Text(
                  status.progressLabel!,
                  style: context.appText.captionMuted,
                ),
              ],
              if (status.statsLabel != null) ...[
                SizedBox(height: spacing.xs),
                Text(status.statsLabel!, style: context.appText.captionMuted),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
