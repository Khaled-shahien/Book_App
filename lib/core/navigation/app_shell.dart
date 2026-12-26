import 'package:book_app/core/navigation/nav_controller.dart';
import 'package:book_app/core/theme/app_theme.dart';
import 'package:book_app/features/account/account_page.dart';
import 'package:book_app/features/browse/browse_page.dart';
import 'package:book_app/features/discover/discover_page.dart';
import 'package:book_app/features/library/library_page.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// The four tabs: at the bottom of a phone, at the side of a tablet.
class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  static const _widthForRail = 640.0;

  final _nav = Get.find<NavController>();

  /// Tabs are built when they are first opened, then kept.
  final _opened = <AppTab>{};

  Widget _pageOf(AppTab tab) => switch (tab) {
    AppTab.discover => const DiscoverPage(),
    AppTab.browse => const BrowsePage(),
    AppTab.library => const LibraryPage(),
    AppTab.account => const AccountPage(),
  };

  @override
  Widget build(BuildContext context) => Obx(() {
    final tab = _nav.tab;
    _opened.add(tab);
    final hasRail = MediaQuery.sizeOf(context).width >= _widthForRail;
    final pages = IndexedStack(
      index: tab.index,
      children: [
        for (final item in AppTab.values)
          // A hidden page must not play animations.
          TickerMode(
            enabled: item == tab,
            child: _opened.contains(item)
                ? _pageOf(item)
                : const SizedBox.shrink(),
          ),
      ],
    );
    return PopScope(
      // Back goes to the first tab, then out of the app.
      canPop: tab == AppTab.discover,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _nav.open(AppTab.discover);
      },
      child: Scaffold(
        body: hasRail
            ? Row(
                children: [
                  NavigationRail(
                    selectedIndex: tab.index,
                    onDestinationSelected: _open,
                    labelType: NavigationRailLabelType.all,
                    groupAlignment: 0,
                    destinations: [
                      for (final item in AppTab.values)
                        NavigationRailDestination(
                          icon: Icon(item.icon),
                          selectedIcon: Icon(item.selectedIcon),
                          label: Text(item.label),
                        ),
                    ],
                  ),
                  VerticalDivider(width: 1, color: context.colors.line),
                  Expanded(child: pages),
                ],
              )
            : pages,
        bottomNavigationBar: hasRail
            ? null
            : DecoratedBox(
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: context.colors.line)),
                ),
                child: NavigationBar(
                  selectedIndex: tab.index,
                  onDestinationSelected: _open,
                  destinations: [
                    for (final item in AppTab.values)
                      NavigationDestination(
                        icon: Icon(item.icon),
                        selectedIcon: Icon(item.selectedIcon),
                        label: item.label,
                      ),
                  ],
                ),
              ),
      ),
    );
  });

  void _open(int index) => _nav.open(AppTab.values[index]);
}
