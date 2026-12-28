import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../l10n.dart';
import '../services/widget_service.dart';
import 'nutrition_screen.dart';
import 'settings_screen.dart';
import 'stats_screen.dart';
import 'today_screen.dart';
import 'weight_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;
  final GlobalKey<TodayScreenState> _todayKey = GlobalKey<TodayScreenState>();
  StreamSubscription<String>? _widgetSub;

  @override
  void initState() {
    super.initState();
    WidgetService.instance.initListener();
    _widgetSub = WidgetService.instance.actions.listen(_handleWidgetAction);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final initial = await WidgetService.instance.consumeInitialAction();
      if (initial != null && mounted) {
        _handleWidgetAction(initial);
      }
    });
  }

  @override
  void dispose() {
    _widgetSub?.cancel();
    super.dispose();
  }

  void _handleWidgetAction(String action) {
    if (!mounted) return;
    Navigator.of(context).popUntil((r) => r.isFirst);
    setState(() => _index = 0);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _todayKey.currentState?.triggerWidgetAction(action);
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final pages = [
      TodayScreen(
        key: _todayKey,
        onOpenNutrition: () => setState(() => _index = 1),
      ),
      const NutritionScreen(),
      const WeightScreen(),
      const StatsScreen(),
      const SettingsScreen(),
    ];
    return Scaffold(
      body: IndexedStack(index: _index, children: pages),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(
              color: cs.outlineVariant.withValues(alpha: 0.35),
            ),
          ),
        ),
        child: NavigationBar(
          selectedIndex: _index,
          onDestinationSelected: (i) => setState(() => _index = i),
          destinations: [
            NavigationDestination(
              icon: const Icon(Icons.bolt_outlined),
              selectedIcon: const Icon(Icons.bolt_rounded),
              label: context.t('navToday'),
            ),
            NavigationDestination(
              icon: const Icon(Icons.spa_outlined),
              selectedIcon: const Icon(Icons.spa_rounded),
              label: context.t('navNutrition'),
            ),
            NavigationDestination(
              icon: const Icon(Icons.monitor_weight_outlined),
              selectedIcon: const Icon(Icons.monitor_weight_rounded),
              label: context.t('navWeight'),
            ),
            NavigationDestination(
              icon: const Icon(Icons.insights_outlined),
              selectedIcon: const Icon(Icons.insights_rounded),
              label: context.t('navStats'),
            ),
            NavigationDestination(
              icon: const Icon(Icons.tune_outlined),
              selectedIcon: const Icon(Icons.tune_rounded),
              label: context.t('navSettings'),
            ),
          ],
        ),
      ),
    );
  }
}
