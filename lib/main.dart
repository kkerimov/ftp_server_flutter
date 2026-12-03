import 'dart:async';

import 'package:flutter/material.dart';

import 'app_state.dart';
import 'app_theme.dart';
import 'screens.dart';
import 'settings.dart';
import 'strings.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final state = AppState();
  await state.initialize();
  runApp(FtpApp(state));
}

class FtpApp extends StatelessWidget {
  final AppState state;

  const FtpApp(this.state, {super.key});

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: state,
    builder: (context, _) {
      final theme = state.themeMode == 'dark'
          ? ThemeMode.dark
          : state.themeMode == 'light'
          ? ThemeMode.light
          : ThemeMode.system;
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        title: tr(state, 'app'),
        themeMode: theme,
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        home: AppGate(state),
      );
    },
  );
}

class AppGate extends StatefulWidget {
  final AppState state;

  const AppGate(this.state, {super.key});

  @override
  State<AppGate> createState() => _AppGateState();
}

class _AppGateState extends State<AppGate> with SingleTickerProviderStateMixin {
  late final AnimationController animation;
  bool splash = true;

  @override
  void initState() {
    super.initState();
    animation = AnimationController(vsync: this, duration: const Duration(milliseconds: 800))
      ..forward();
    Future<void>.delayed(const Duration(milliseconds: 950), () {
      if (mounted) setState(() => splash = false);
    });
  }

  @override
  void dispose() {
    animation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    if (splash) {
      final colors = Theme.of(context).colorScheme;
      return Scaffold(
        body: Center(
          child: FadeTransition(
            opacity: animation,
            child: ScaleTransition(
              scale: Tween<double>(
                begin: 0.92,
                end: 1.0,
              ).animate(CurvedAnimation(parent: animation, curve: Curves.easeOutCubic)),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(28),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [colors.primaryContainer, colors.secondaryContainer],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(Icons.hub_rounded, size: 68, color: colors.primary),
                  ),
                  const SizedBox(height: 22),
                  Text(
                    tr(s, 'app'),
                    style: Theme.of(
                      context,
                    ).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    decoration: BoxDecoration(
                      color: colors.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      isAppActive ? tr(s, 'proEdition') : tr(s, 'free'),
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: colors.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }
    if (s.locked) return PinPadPage(s, mode: PinMode.unlock);
    if (!s.accepted) return PrivacyPage(s, initial: true);
    if (!s.setupComplete) return SetupPage(s);
    return HomeShell(s);
  }
}

class HomeShell extends StatefulWidget {
  final AppState state;

  const HomeShell(this.state, {super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int index = 0;

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    final colors = Theme.of(context).colorScheme;
    final titles = ['dashboard', 'server', 'devices', 'logs', 'settings'];
    final tabs = [DashboardPage(s), ServerPage(s), DevicesPage(s), LogsPage(s), SettingsPage(s)];
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Text(tr(s, titles[index]), style: const TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(width: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
              decoration: BoxDecoration(
                color: s.running
                    ? AppTheme.successColor.withValues(alpha: 0.14)
                    : colors.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: s.running ? AppTheme.successColor : colors.outline,
                    ),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    s.running ? tr(s, 'running') : tr(s, 'stopped'),
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: s.running ? AppTheme.successColor : colors.onSurfaceVariant,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          if (index == 0)
            IconButton(
              tooltip: tr(s, 'refresh'),
              icon: const Icon(Icons.refresh_rounded),
              onPressed: s.refresh,
            ),
          if (!isAppActive)
            IconButton(
              tooltip: tr(s, 'pro'),
              icon: const Icon(Icons.workspace_premium_rounded, color: AppTheme.proGold),
              onPressed: () =>
                  Navigator.push(context, MaterialPageRoute(builder: (_) => ProPage(s))),
            ),
        ],
      ),
      body: SafeArea(
        child: IndexedStack(index: index, children: tabs),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        onDestinationSelected: (v) => setState(() => index = v),
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.dashboard_outlined),
            selectedIcon: const Icon(Icons.dashboard_rounded),
            label: tr(s, 'dashboard'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.dns_outlined),
            selectedIcon: const Icon(Icons.dns_rounded),
            label: tr(s, 'server'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.devices_outlined),
            selectedIcon: const Icon(Icons.devices_rounded),
            label: tr(s, 'devices'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.receipt_long_outlined),
            selectedIcon: const Icon(Icons.receipt_long_rounded),
            label: tr(s, 'logs'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.settings_outlined),
            selectedIcon: const Icon(Icons.settings_rounded),
            label: tr(s, 'settings'),
          ),
        ],
      ),
    );
  }
}
