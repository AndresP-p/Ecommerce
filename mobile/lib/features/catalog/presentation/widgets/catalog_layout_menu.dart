import 'package:flutter/material.dart';

enum CatalogLayout {
  compact('Lista compacta', Icons.view_list_outlined),
  grid('Cuadrícula', Icons.grid_view_outlined),
  collection('Colección', Icons.view_agenda_outlined);

  const CatalogLayout(this.label, this.icon);
  final String label;
  final IconData icon;
}

/// One 48dp anchor; labels and selection appear only when its menu is open.
class CatalogLayoutMenu extends StatelessWidget {
  const CatalogLayoutMenu({
    super.key,
    required this.layout,
    required this.onChanged,
  });
  final CatalogLayout layout;
  final ValueChanged<CatalogLayout> onChanged;

  @override
  Widget build(BuildContext context) => MenuAnchor(
    menuChildren: [
      for (final option in CatalogLayout.values)
        MenuItemButton(
          leadingIcon: Icon(option.icon),
          trailingIcon: option == layout ? const Icon(Icons.check) : null,
          onPressed: () => onChanged(option),
          child: Text(option.label),
        ),
    ],
    builder: (context, controller, child) => SizedBox.square(
      dimension: 48,
      child: IconButton(
        key: const Key('catalog-layout'),
        tooltip: 'Cambiar vista: ${layout.label}',
        onPressed: () =>
            controller.isOpen ? controller.close() : controller.open(),
        icon: Icon(layout.icon),
      ),
    ),
  );
}
