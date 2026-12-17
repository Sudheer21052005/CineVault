import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';

import '../app/navigation_scope.dart';
import '../app/route_contract.dart';
import '../core/material.dart';
import '../providers/appearance.dart';
import '../providers/browsing_preferences.dart';
import 'browse.dart';
import 'design_system.dart';
import 'library.dart';
import 'search.dart';
import 'quick_log.dart';

class MainShell extends StatefulWidget {
  const MainShell({
    required this.tab,
    required this.searchRoute,
    required this.covered,
    super.key,
  });

  final AppTab tab;
  final TabRoute searchRoute;
  final bool covered;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  final _visited = <AppTab>{};

  @override
  Widget build(BuildContext context) {
    if (!widget.covered) _visited.add(widget.tab);
    return IndexedStack(
      index: widget.tab.index,
      children: [
        for (final tab in AppTab.values)
          TickerMode(
            enabled: tab == widget.tab && !widget.covered,
            child: HeroMode(
              enabled: tab == widget.tab,
              child: ExcludeFocus(
                excluding: tab != widget.tab,
                child: _visited.contains(tab)
                    ? switch (tab) {
                        AppTab.home => const HomePage(),
                        AppTab.discover => const DiscoverPage(),
                        AppTab.movies => const MoviesPage(),
                        AppTab.tv => const TvShowsPage(),
                        AppTab.nowPlaying => const NowPlayingPage(),
                        AppTab.search => SearchPage(
                          location: widget.searchRoute,
                        ),
                        AppTab.watchlist => const MyLibraryPage(),
                        AppTab.stats => const StatisticsPage(),
                      }
                    : const SizedBox.shrink(),
              ),
            ),
          ),
      ],
    );
  }
}

class ResponsiveShell extends StatelessWidget {
  const ResponsiveShell({
    required this.tab,
    required this.covered,
    required this.child,
    required this.onAbout,
    this.routeLabel,
    super.key,
  });
  final AppTab tab;
  final bool covered;
  final Widget child;
  final VoidCallback onAbout;
  final String? routeLabel;

  @override
  Widget build(BuildContext context) {
    final width = CineLayout.widthOf(context);
    final mobile = width == CineWidth.compact;
    final showBar =
        !covered ||
        !mobile ||
        context.select<BrowsingPreferences, bool>((p) => p.quickLogEnabled);
    final navigation = CineNavigation.of(context);
    void search() => navigation.focusSearch(context);
    final light = Theme.of(context).brightness == Brightness.light;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: (light ? SystemUiOverlayStyle.dark : SystemUiOverlayStyle.light)
          .copyWith(
            statusBarColor: Colors.transparent,
            systemNavigationBarColor: context.cine.surface,
          ),
      child: CallbackShortcuts(
        bindings: <ShortcutActivator, VoidCallback>{
          const SingleActivator(LogicalKeyboardKey.keyK, control: true): search,
          const SingleActivator(LogicalKeyboardKey.keyK, meta: true): search,
        },
        child: Focus(
          autofocus: true,
          skipTraversal: true,
          child: Scaffold(
            bottomNavigationBar: mobile
                ? KeyedSubtree(
                    key: const ValueKey('mobile-bottom-nav'),
                    child: _BottomBar(active: tab),
                  )
                : null,
            body: Row(
              children: [
                if (!mobile)
                  KeyedSubtree(
                    key: ValueKey(
                      width == CineWidth.expanded
                          ? 'desktop-sidebar'
                          : 'tablet-rail',
                    ),
                    child: _SideBar(
                      active: tab,
                      expanded: width == CineWidth.expanded,
                      onAbout: onAbout,
                    ),
                  ),
                Expanded(
                  child: Column(
                    children: [
                      if (showBar)
                        _TopBar(
                          mobile: mobile,
                          active: tab,
                          routeLabel: routeLabel,
                          search: search,
                          back: covered && !mobile
                              ? () => navigation.back(context)
                              : null,
                        ),
                      Expanded(
                        child: MediaQuery.removePadding(
                          context: context,
                          removeTop: showBar,
                          removeBottom: mobile,
                          // Navigator route barriers must not hide the persistent
                          // navigation controls from the accessibility tree.
                          child: Semantics(
                            container: true,
                            explicitChildNodes: true,
                            child: child,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

typedef _Destination = ({AppTab tab, String label, IconData icon});

const _home = (tab: AppTab.home, label: 'Home', icon: Icons.home_rounded);
const _discover = (
  tab: AppTab.discover,
  label: 'Discover',
  icon: Icons.explore_outlined,
);
const _search = (
  tab: AppTab.search,
  label: 'Search',
  icon: Icons.search_rounded,
);
const _library = (
  tab: AppTab.watchlist,
  label: 'Library',
  icon: Icons.bookmarks_outlined,
);
const _movies = (
  tab: AppTab.movies,
  label: 'Movies',
  icon: Icons.movie_creation_outlined,
);
const _tv = (tab: AppTab.tv, label: 'TV Shows', icon: Icons.tv_rounded);
const _now = (
  tab: AppTab.nowPlaying,
  label: 'Now Playing',
  icon: Icons.local_activity_outlined,
);
const _watchlist = (
  tab: AppTab.watchlist,
  label: 'My Library',
  icon: Icons.bookmark_border_rounded,
);
const _stats = (
  tab: AppTab.stats,
  label: 'Statistics',
  icon: Icons.bar_chart_rounded,
);

String _section(AppTab tab) => switch (tab) {
  AppTab.home => 'Home',
  AppTab.discover => 'Discover',
  AppTab.movies => 'Discover / Movies',
  AppTab.tv => 'Discover / TV Shows',
  AppTab.nowPlaying => 'Discover / Now Playing',
  AppTab.search => 'Search',
  AppTab.watchlist => 'My Library',
  AppTab.stats => 'Library / Statistics',
};

void _select(BuildContext context, AppTab tab) {
  final navigator = CineNavigation.of(context);
  if (tab == AppTab.search) {
    navigator.focusSearch(context);
  } else {
    navigator.select(context, tab);
  }
}

class CineBrand extends StatelessWidget {
  const CineBrand({this.markOnly = false, super.key});
  final bool markOnly;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      SvgPicture.asset(
        'assets/images/branding/cinevault_emblem.svg',
        width: 30,
        height: 30,
        excludeFromSemantics: true,
      ),
      if (!markOnly) ...[
        const SizedBox(width: 9),
        Flexible(
          child: Text(
            'CineVault',
            style: cineDisplay(context, 23),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    ],
  );
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.mobile,
    required this.active,
    required this.search,
    this.back,
    this.routeLabel,
  });
  final bool mobile;
  final AppTab active;
  final VoidCallback search;
  final VoidCallback? back;
  final String? routeLabel;

  @override
  Widget build(BuildContext context) {
    final shortcut = Theme.of(context).platform == TargetPlatform.macOS
        ? '⌘ K'
        : 'Ctrl K';
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.cine.canvas,
        border: Border(bottom: BorderSide(color: context.cine.outline)),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: CineLayout.gutterOf(context),
            vertical: mobile ? 7 : 10,
          ),
          child: Row(
            children: [
              if (back != null) ...[
                BackButton(onPressed: back),
                const SizedBox(width: 5),
              ],
              Expanded(
                child: mobile
                    ? const CineBrand()
                    : Text(
                        routeLabel ?? _section(active),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: context.cine.muted,
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
              ),
              if (!mobile) const _AppearanceButton(),
              QuickLogButton(
                compact:
                    mobile || CineLayout.widthOf(context) != CineWidth.expanded,
              ),
              if (!mobile) const SizedBox(width: 12),
              if (mobile)
                IconButton(
                  onPressed: search,
                  tooltip: 'Global search',
                  icon: const Icon(Icons.search_rounded),
                )
              else
                SizedBox(
                  width: CineLayout.widthOf(context) == CineWidth.expanded
                      ? 324
                      : 260,
                  child: OutlinedButton(
                    onPressed: search,
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.search_rounded,
                          size: 18,
                          color: context.cine.muted,
                        ),
                        const SizedBox(width: 9),
                        const Expanded(
                          child: Text(
                            'Search titles',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Text(shortcut, style: cineLabel(context, size: 10)),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SideBar extends StatelessWidget {
  const _SideBar({
    required this.active,
    required this.expanded,
    required this.onAbout,
  });
  final AppTab active;
  final bool expanded;
  final VoidCallback onAbout;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: expanded ? 220 : 76,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: context.cine.surface,
        border: Border(right: BorderSide(color: context.cine.outline)),
      ),
      child: SafeArea(
        right: false,
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(
                expanded ? 20 : 10,
                18,
                expanded ? 15 : 10,
                20,
              ),
              child: Align(
                alignment: expanded ? Alignment.centerLeft : Alignment.center,
                child: CineBrand(markOnly: !expanded),
              ),
            ),
            Expanded(
              child: ListView(
                padding: EdgeInsets.symmetric(horizontal: expanded ? 11 : 8),
                children: expanded
                    ? [
                        for (final destination in [_home, _discover, _search])
                          _row(context, destination),
                        const _SideLabel('Catalogue'),
                        for (final destination in [_movies, _tv, _now])
                          _row(context, destination),
                        const _SideLabel('Your library'),
                        for (final destination in [_watchlist, _stats])
                          _row(context, destination),
                      ]
                    : [
                        for (final destination in [
                          _home,
                          _discover,
                          _search,
                          _library,
                        ])
                          _row(context, destination),
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 8),
                          child: Divider(),
                        ),
                        for (final destination in [_movies, _tv, _now, _stats])
                          _row(context, destination),
                      ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(11),
              child: Builder(
                builder: (context) => _NavButton(
                  label: 'About CineVault',
                  icon: Icons.info_outline_rounded,
                  selected: false,
                  compact: !expanded,
                  onTap: onAbout,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _row(BuildContext context, _Destination target) => Padding(
    padding: const EdgeInsets.only(bottom: 3),
    child: _NavButton(
      label: target.label,
      icon: target.icon,
      compact: !expanded,
      selected: target.tab == active,
      onTap: () => _select(context, target.tab),
    ),
  );
}

class _SideLabel extends StatelessWidget {
  const _SideLabel(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(11, 21, 0, 8),
    child: Text(text.toUpperCase(), style: cineLabel(context, size: 10)),
  );
}

class _NavButton extends StatelessWidget {
  const _NavButton({
    required this.label,
    required this.icon,
    required this.selected,
    required this.compact,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final bool compact;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(12);
    final color = selected ? context.cine.accent : context.cine.muted;
    final card = Material(
      color: selected ? context.cine.selection : Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(
          color: selected ? context.cine.selectionBorder : Colors.transparent,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        focusColor: context.cine.accent.withValues(alpha: .3),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 47),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 0 : 12,
              vertical: 10,
            ),
            child: compact
                ? Center(child: Icon(icon, color: color, size: 23))
                : Row(
                    children: [
                      Icon(icon, color: color, size: 21),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Text(
                          label,
                          style: TextStyle(
                            color: selected
                                ? context.cine.ink
                                : context.cine.muted,
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
    return Semantics(
      container: true,
      selected: selected,
      button: true,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      child: compact
          ? Tooltip(message: label, excludeFromSemantics: true, child: card)
          : card,
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.active});
  final AppTab active;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: context.cine.surface,
      border: Border(top: BorderSide(color: context.cine.outline)),
    ),
    child: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 7),
        child: Row(
          children: [
            for (final tab in [_home, _discover, _search, _library])
              Expanded(
                child: _BottomItem(
                  tab: tab,
                  active: active.destination == tab.tab,
                ),
              ),
            const _AppearanceButton(),
          ],
        ),
      ),
    ),
  );
}

class _AppearanceButton extends StatelessWidget {
  const _AppearanceButton();

  @override
  Widget build(BuildContext context) {
    final mode = context.watch<AppearanceController>().mode;
    const choices = {
      ThemeMode.light: ('Light', Icons.light_mode_outlined),
      ThemeMode.dark: ('Dark', Icons.dark_mode_outlined),
      ThemeMode.system: ('System', Icons.brightness_auto_outlined),
    };
    return MenuAnchor(
      menuChildren: [
        for (final entry in choices.entries)
          MenuItemButton(
            leadingIcon: Icon(entry.value.$2, size: 20),
            trailingIcon: entry.key == mode
                ? Icon(Icons.check_rounded, color: context.cine.accent)
                : const SizedBox(width: 24),
            onPressed: () =>
                context.read<AppearanceController>().select(entry.key),
            child: Semantics(
              selected: mode == entry.key,
              child: Text(entry.value.$1),
            ),
          ),
      ],
      builder: (context, controller, _) => IconButton(
        tooltip: 'Appearance',
        icon: Icon(choices[mode]!.$2, color: context.cine.muted, size: 22),
        onPressed: () =>
            controller.isOpen ? controller.close() : controller.open(),
      ),
    );
  }
}

class _BottomItem extends StatelessWidget {
  const _BottomItem({required this.tab, required this.active});
  final _Destination tab;
  final bool active;

  void _select(BuildContext context) {
    final nav = CineNavigation.of(context);
    if (active && tab.tab == AppTab.search) {
      nav.focusSearch(context);
    } else {
      nav.selectDestination(context, tab.tab);
    }
  }

  @override
  Widget build(BuildContext context) => Semantics(
    selected: active,
    button: true,
    label: tab.label,
    onTap: () => _select(context),
    excludeSemantics: true,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: AnimatedContainer(
        duration: cineMotion(context),
        curve: Curves.easeOutCubic,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          color: active ? context.cine.selection : Colors.transparent,
        ),
        child: Material(
          borderRadius: BorderRadius.circular(12),
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => _select(context),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(5, 6, 5, 6),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    tab.icon,
                    size: 23,
                    color: active ? context.cine.accent : context.cine.muted,
                  ),
                  const SizedBox(height: 3),
                  SizedBox(
                    height: 15,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        tab.label,
                        style: TextStyle(
                          color: active ? context.cine.ink : context.cine.muted,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
