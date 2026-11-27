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
    required this.controller,
    required this.hintText,
    this.onSubmitted,
    this.onSearchTap,
    this.isSearching = false,
    this.searchButtonTooltip,
    this.extraActions = const <Widget>[],
  });

  final TextEditingController controller;
  final String hintText;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback? onSearchTap;
  final bool isSearching;
  final String? searchButtonTooltip;
  final List<Widget> extraActions;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final searchTooltip =
        searchButtonTooltip ?? l10n.widgetSearchDefaultTooltip;
    return AppTextField(
      controller: controller,
      hintText: hintText,
      textInputAction: TextInputAction.search,
      onFieldSubmitted: onSubmitted,
      suffix: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ...extraActions,
          AppIconButton(
            tooltip: searchTooltip,
            semanticLabel: searchTooltip,
            iconColor: context.appTextPalette.primary,
            icon: isSearching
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
