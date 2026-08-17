import 'dart:async';

import 'package:app_toolbox/app_toolbox.dart';
import 'package:flutter/material.dart';

void main() {
  runApp(const ExampleApp());
}

class ExampleApp extends StatefulWidget {
  const ExampleApp({super.key});

  @override
  State<ExampleApp> createState() => _ExampleAppState();
}

class _ExampleAppState extends State<ExampleApp> {
  final navigatorKey = GlobalKey<NavigatorState>();
  final positionStorage = _MemoryPositionStorage();
  late final AppToolboxRegistry registry = AppToolboxRegistry(
    snapshots: [
      AppToolboxSnapshot(
        id: 'build-mode',
        title: 'Build mode',
        description: 'The active Flutter build mode.',
        read: () => const String.fromEnvironment(
          'FLUTTER_BUILD_MODE',
          defaultValue: 'debug',
        ),
      ),
      AppToolboxSnapshot(
        id: 'counter',
        title: 'Counter',
        description: 'A live value from the example application.',
        read: () => _counter,
      ),
    ],
    actions: [
      AppToolboxAction(
        id: 'reset-counter',
        title: 'Reset counter',
        requiresConfirmation: true,
        confirm: _confirmReset,
        execute: _resetCounter,
      ),
      AppToolboxAction(
        id: 'simulate-work',
        title: 'Simulate work',
        timeout: Duration(seconds: 3),
        execute: _simulateWork,
      ),
    ],
    panels: const [
      AppToolboxPanel(id: 'about', title: 'About', builder: _buildAboutPanel),
    ],
  );

  int _counter = 0;

  Future<bool> _confirmReset() async {
    final context = navigatorKey.currentState?.context;
    if (context == null) {
      return false;
    }
    return await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Reset counter?'),
            content: const Text('This demonstrates action confirmation.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text('Reset'),
              ),
            ],
          ),
        ) ??
        false;
  }

  Future<void> _resetCounter() async {
    setState(() => _counter = 0);
  }

  Future<void> _simulateWork() async {
    await Future<void>.delayed(const Duration(milliseconds: 600));
    if (mounted) {
      setState(() => _counter++);
    }
  }

  static Widget _buildAboutPanel(
    BuildContext context,
    AppToolboxController controller,
  ) {
    return _AboutPanel(controller: controller);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: navigatorKey,
      theme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true),
      builder: (context, child) => AppToolbox(
        registry: registry,
        positionStorage: positionStorage,
        triggerBuilder: (context, open) => IconButton.filled(
          tooltip: 'Open app toolbox',
          onPressed: open,
          icon: const Icon(Icons.build_outlined),
        ),
        pageBuilder: (context, controller) =>
            _ToolboxPage(controller: controller),
        child: child ?? const SizedBox.shrink(),
      ),
      home: const _HomePage(),
    );
  }
}

class _HomePage extends StatefulWidget {
  const _HomePage();

  @override
  State<_HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<_HomePage> {
  int counter = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('app_toolbox example')),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Page state counter: $counter'),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () => setState(() => counter++),
              child: const Text('Increment'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ToolboxPage extends StatelessWidget {
  const _ToolboxPage({required this.controller});

  final AppToolboxController controller;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) => Scaffold(
        appBar: AppBar(
          title: const Text('Runtime toolbox'),
          leading: IconButton(
            tooltip: 'Close',
            onPressed: controller.close,
            icon: const Icon(Icons.close),
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text('Snapshots', style: Theme.of(context).textTheme.titleLarge),
            for (final snapshot in controller.registry.snapshots)
              ListTile(
                title: Text(snapshot.title),
                subtitle: Text(
                  '${snapshot.description ?? ''}\n${snapshot.read()}',
                ),
              ),
            const SizedBox(height: 16),
            Text('Actions', style: Theme.of(context).textTheme.titleLarge),
            for (final action in controller.visibleActions)
              ListTile(
                title: Text(action.title),
                subtitle: action.description == null
                    ? null
                    : Text(action.description!),
                trailing: FilledButton(
                  onPressed: controller.isActionRunning(action.id)
                      ? null
                      : () async {
                          final success = await controller.runAction(action.id);
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(success ? 'Completed' : 'Failed'),
                            ),
                          );
                        },
                  child: Text(
                    controller.isActionRunning(action.id) ? 'Running' : 'Run',
                  ),
                ),
              ),
            const SizedBox(height: 16),
            Text('Panels', style: Theme.of(context).textTheme.titleLarge),
            for (final panel in controller.registry.panels)
              panel.builder(context, controller),
          ],
        ),
      ),
    );
  }
}

class _AboutPanel extends StatelessWidget {
  const _AboutPanel({required this.controller});

  final AppToolboxController controller;

  @override
  Widget build(BuildContext context) {
    return const Card(
      child: ListTile(
        leading: Icon(Icons.info_outline),
        title: Text('About'),
        subtitle: Text('This panel is supplied by the application registry.'),
      ),
    );
  }
}

class _MemoryPositionStorage implements AppToolboxPositionStorage {
  AppToolboxPosition? _position;

  @override
  Future<AppToolboxPosition?> read() async => _position;

  @override
  Future<void> write(AppToolboxPosition position) async {
    _position = position;
  }
}
