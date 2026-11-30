import 'package:flutter/material.dart';
import '../../../widgets/dashboard/dashboard_style.dart';

class VeloraBottomBar extends StatelessWidget {
  final int currentIndex;
  final bool side;
  final ValueChanged<int> onTap;
  const VeloraBottomBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
    this.side = false,
  });

  Widget _item(int index, String label, IconData icon) {
    final selected = index == currentIndex;
    final color = selected ? DashboardStyle.primary : DashboardStyle.secondary;
    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        onTap: () => onTap(index),
        borderRadius: BorderRadius.circular(16),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: selected
                        ? DashboardStyle.border
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: SizedBox(
                    width: 44,
                    height: 30,
                    child: Icon(icon, color: color, size: 22),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    color: color,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _add() => Center(
    heightFactor: 1,
    child: SizedBox(
      width: 52,
      height: 52,
      child: Material(
        color: DashboardStyle.primary,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: () => onTap(2),
          child: Semantics(
            button: true,
            label: 'Add Item',
            child: const Tooltip(
              message: 'Add Item',
              excludeFromSemantics: true,
              child: Icon(Icons.add, color: Colors.white, size: 30),
            ),
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final destinations = [
      _item(0, 'Home', Icons.home_rounded),
      _item(1, 'Inventory', Icons.inventory_2_outlined),
      _add(),
      _item(3, 'Discover', Icons.explore_outlined),
      _item(4, 'Profile', Icons.person_outline_rounded),
    ];
    return side
        ? Material(
            color: Colors.white,
            child: SafeArea(
              child: SizedBox(
                width: 92,
                child: ListView(
                  padding: const EdgeInsets.all(8),
                  children: destinations,
                ),
              ),
            ),
          )
        : Material(
            color: DashboardStyle.background,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.white,
                border: const Border(
                  top: BorderSide(color: DashboardStyle.border),
                ),
                boxShadow: [
                  BoxShadow(
                    color: DashboardStyle.forest.withValues(alpha: .02),
                    blurRadius: 8,
                    offset: const Offset(0, -1),
                  ),
                ],
              ),
              child: SafeArea(
                top: false,
                child: Center(
                  heightFactor: 1,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 800),
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Row(
                        children: [
                          for (final destination in destinations)
                            Expanded(child: destination),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
  }
}
