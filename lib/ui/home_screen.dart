import 'package:flutter/material.dart';

import '../data/app_state.dart';
import 'app_scope.dart';
import 'catalog_screen.dart';
import 'counter_screen.dart';
import 'instruments_screen.dart';
import 'register_screen.dart';
import 'settings_screen.dart';
import 'theme.dart';

/// The shell: a bottom navigation between the counter, the price list, the
/// register, the weights-and-measures tracker and settings. A loud banner sits
/// above everything when the saved data could not be read or a write failed.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    return AnimatedBuilder(
      animation: state,
      builder: (context, _) {
        final now = DateTime.now();
        final due = state.instruments.dueCount(now);
        final screens = const [
          CounterScreen(),
          CatalogScreen(),
          RegisterScreen(),
          InstrumentsScreen(),
          SettingsScreen(),
        ];
        return Scaffold(
          body: SafeArea(
            bottom: false,
            child: Column(
              children: [
                _Banners(state: state),
                Expanded(child: screens[_index]),
              ],
            ),
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _index,
            onDestinationSelected: (i) => setState(() => _index = i),
            destinations: [
              const NavigationDestination(
                  icon: Icon(Icons.point_of_sale_outlined),
                  selectedIcon: Icon(Icons.point_of_sale),
                  label: 'Counter'),
              const NavigationDestination(
                  icon: Icon(Icons.inventory_2_outlined),
                  selectedIcon: Icon(Icons.inventory_2),
                  label: 'Items'),
              const NavigationDestination(
                  icon: Icon(Icons.receipt_long_outlined),
                  selectedIcon: Icon(Icons.receipt_long),
                  label: 'Register'),
              NavigationDestination(
                  icon: Badge(
                    isLabelVisible: due > 0,
                    label: Text('$due'),
                    child: const Icon(Icons.straighten_outlined),
                  ),
                  selectedIcon: const Icon(Icons.straighten),
                  label: 'Measures'),
              const NavigationDestination(
                  icon: Icon(Icons.settings_outlined),
                  selectedIcon: Icon(Icons.settings),
                  label: 'Settings'),
            ],
          ),
        );
      },
    );
  }
}

class _Banners extends StatelessWidget {
  const _Banners({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final children = <Widget>[];
    if (state.isDamaged) {
      children.add(_Banner(
        color: AppTheme.alertInk,
        icon: Icons.error_outline,
        text: 'The saved data on this device could not be read. Nothing has '
            'been changed. If you have a backup, restore it before using the '
            'app; otherwise discard the damaged data to start fresh.',
        actionLabel: 'Discard damaged data',
        onAction: () => _confirmDiscard(context, state),
      ));
    }
    if (state.saveError != null) {
      children.add(_Banner(
        color: AppTheme.alertInk,
        icon: Icons.sync_problem,
        text: '${state.saveError} Your last change is on screen but may not '
            'be kept. Export a backup from Settings.',
      ));
    }
    if (!state.isPersistent && !state.isDamaged) {
      children.add(_Banner(
        color: theme.colorScheme.tertiary,
        icon: Icons.save_outlined,
        text: 'This device did not give the app storage, so nothing will be '
            'kept after you close it. The counter still works for now.',
      ));
    }
    if (children.isEmpty) return const SizedBox.shrink();
    return Column(children: children);
  }

  Future<void> _confirmDiscard(BuildContext context, AppState state) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Discard the damaged data?'),
        content: const Text(
            'This erases the unreadable data on this device and starts an '
            'empty shop. It cannot be undone. Restore a backup instead if you '
            'have one.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Keep it')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Discard')),
        ],
      ),
    );
    if (ok == true) await state.deleteEverything();
  }
}

class _Banner extends StatelessWidget {
  const _Banner({
    required this.color,
    required this.icon,
    required this.text,
    this.actionLabel,
    this.onAction,
  });

  final Color color;
  final IconData icon;
  final String text;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, color: Colors.white, size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(text,
                      style: const TextStyle(
                          color: Colors.white, fontSize: 15, height: 1.3)),
                ),
              ],
            ),
            if (actionLabel != null)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: onAction,
                  style: TextButton.styleFrom(foregroundColor: Colors.white),
                  child: Text(actionLabel!),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
