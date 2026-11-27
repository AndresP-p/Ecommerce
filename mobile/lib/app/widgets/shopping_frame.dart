import 'package:flutter/material.dart';

import '../../shared/presentation/app_motion.dart';
import 'app_update_tile.dart';

/// Owns the navigation layout, not the shopping or authentication state.
class ShoppingFrame extends StatelessWidget {
  const ShoppingFrame({
    super.key,
    required this.body,
    required this.section,
    required this.units,
    required this.onSelected,
    this.appBar,
    this.onAccount,
    this.onHelp,
  });
  final Widget body;
  final PreferredSizeWidget? appBar;
  final VoidCallback? onAccount, onHelp;
  final int section, units;
  final ValueChanged<int> onSelected;
  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 840;
    final destinations = [
      const NavigationDestination(
        icon: Icon(Icons.storefront_outlined),
        selectedIcon: Icon(Icons.storefront),
        label: 'Catálogo',
      ),
      NavigationDestination(
        tooltip: 'Ver carrito',
        icon: Semantics(
          label: units == 1
              ? '1 unidad en el carrito'
              : '$units unidades en el carrito',
          excludeSemantics: true,
          child: Badge(
            isLabelVisible: units > 0,
            label: AnimatedSwitcher(
              duration: AppMotion.feedback(context),
              transitionBuilder: (child, animation) => FadeTransition(
                opacity: animation,
                child: ScaleTransition(
                  scale: Tween<double>(begin: 0.82, end: 1).animate(
                    CurvedAnimation(
                      parent: animation,
                      curve: Curves.easeOutCubic,
                    ),
                  ),
                  child: child,
                ),
              ),
              child: Text(units > 99 ? '99+' : '$units', key: ValueKey(units)),
            ),
            child: const Icon(Icons.shopping_bag_outlined),
          ),
        ),
        label: 'Carrito',
      ),
      const NavigationDestination(
        icon: Icon(Icons.receipt_long_outlined),
        selectedIcon: Icon(Icons.receipt_long),
        label: 'Pedidos',
      ),
    ];
    return Scaffold(
      appBar: appBar,
      drawer: onAccount == null
          ? null
          : Drawer(
              child: SafeArea(
                child: ListView(
                  children: [
                    if (AppUpdateTile.configured) const AppUpdateTile(),
                    ListTile(
                      leading: const Icon(Icons.person_outline),
                      title: const Text('Cuenta'),
                      onTap: () {
                        Navigator.of(context).pop();
                        onAccount!();
                      },
                    ),
                    if (onHelp != null)
                      ListTile(
                        leading: const Icon(Icons.help_outline),
                        title: const Text('Ayuda'),
                        onTap: () {
                          Navigator.of(context).pop();
                          onHelp!();
                        },
                      ),
                  ],
                ),
              ),
            ),
      body: wide
          ? Row(
              children: [
                SafeArea(
                  right: false,
                  child: NavigationRail(
                    selectedIndex: section,
                    onDestinationSelected: onSelected,
                    labelType: NavigationRailLabelType.all,
                    destinations: destinations
                        .map(
                          (item) => NavigationRailDestination(
                            icon: Tooltip(
                              message: item.tooltip ?? item.label,
                              child: item.icon,
                            ),
                            selectedIcon: item.selectedIcon,
                            label: Text(item.label),
                          ),
                        )
                        .toList(),
                  ),
                ),
                const VerticalDivider(width: 1),
                Expanded(child: body),
              ],
            )
          : body,
      bottomNavigationBar: wide
          ? null
          : DecoratedBox(
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(
                    color: Theme.of(context).colorScheme.outlineVariant,
                  ),
                ),
              ),
              child: NavigationBar(
                selectedIndex: section,
                onDestinationSelected: onSelected,
                animationDuration: AppMotion.stateChange(context),
                destinations: destinations,
              ),
            ),
    );
  }
}
