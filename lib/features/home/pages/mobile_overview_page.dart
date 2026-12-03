import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/clips/pages/clips_overview_page.dart';
import 'package:sakuramedia/features/home/providers/mobile_overview_tab_index_provider.dart';
import 'package:sakuramedia/features/home/widgets/home_top_tab_scaffold.dart';
import 'package:sakuramedia/features/home/widgets/mobile_overview_my_tab.dart';
import 'package:sakuramedia/features/moments/pages/moments_page.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/widgets/base/actions/app_glass_icon_button.dart';

class MobileOverviewPage extends ConsumerStatefulWidget {
  const MobileOverviewPage({super.key});

  @override
  ConsumerState<MobileOverviewPage> createState() => _MobileOverviewPageState();
}

class _MobileOverviewPageState extends ConsumerState<MobileOverviewPage>
    with SingleTickerProviderStateMixin {
  static const int _tabCount = 4;

  late final TabController _tabController;
  late final MobileOverviewTabIndex _tabIndex;
  int _selectedTabIndex = 0;

  @override
  void initState() {
    super.initState();
    _tabIndex = ref.read(mobileOverviewTabIndexProvider.notifier);
    _tabController = TabController(length: _tabCount, vsync: this)
      ..addListener(_reportTab);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _reportTab();
    });
  }

  @override
  void dispose() {
    _tabController
      ..removeListener(_reportTab)
      ..dispose();
    super.dispose();
  }

  void _reportTab() {
    final nextIndex = _tabController.index;
    _tabIndex.report(nextIndex);
    if (nextIndex != _selectedTabIndex && mounted) {
      setState(() => _selectedTabIndex = nextIndex);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(mobileOverviewTabIndexProvider.notifier);
    final l10n = AppLocalizations.of(context);
    return HomeTopTabScaffold(
      mobile: true,
      controller: _tabController,
      selectedIndex: _selectedTabIndex,
      mobileLeading: AppGlassIconButton(
        key: const Key('mobile-overview-menu-button'),
        tooltip: l10n.overviewOpenMenu,
        semanticLabel: l10n.overviewOpenMenu,
        icon: Icons.menu_rounded,
        onPressed: () => Scaffold.maybeOf(context)?.openDrawer(),
      ),
      tabs: <Widget>[
        Tab(text: l10n.overviewTabHome),
        Tab(text: l10n.overviewTabPlaylists),
        Tab(text: l10n.overviewTabMoments),
        Tab(text: l10n.overviewTabClips),
      ],
      children: <Widget>[
        const MobileOverviewMyTab(),
        const MobileOverviewPlaylistsTab(),
        Consumer(
          builder: (context, ref, _) => MomentsContent(
            mobile: true,
            enabled: ref.watch(mobileOverviewTabIndexProvider) == 2,
          ),
        ),
        const ClipsOverviewContent(mobile: true),
      ],
    );
  }
}
