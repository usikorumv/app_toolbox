import 'package:app_toolbox/app_toolbox.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget buildToolbox({
  AppToolboxController? controller,
  AppToolboxRegistry registry = const AppToolboxRegistry(),
  AppToolboxPolicy policy = const AppToolboxPolicy(),
  Key? pageKey,
  bool dismissOnBarrierTap = false,
  bool showBarrier = true,
  AppToolboxErrorBuilder? errorBuilder,
  void Function(Object, StackTrace)? onError,
  required Widget Function(BuildContext, AppToolboxController) pageBuilder,
}) {
  return MaterialApp(
    home: AppToolbox(
      controller: controller,
      registry: registry,
      policy: policy,
      pageKey: pageKey,
      dismissOnBarrierTap: dismissOnBarrierTap,
      showBarrier: showBarrier,
      errorBuilder: errorBuilder,
      onError: onError,
      triggerBuilder: (context, open) => IconButton(
        key: const ValueKey('open'),
        onPressed: open,
        icon: const Icon(Icons.build),
      ),
      pageBuilder: pageBuilder,
      child: const Scaffold(body: Text('application')),
    ),
  );
}

class _TestRouterDelegate extends RouterDelegate<Object> with ChangeNotifier {
  _TestRouterDelegate(this.child);

  final Widget child;
  var popCalls = 0;

  @override
  Widget build(BuildContext context) => child;

  @override
  Future<void> setNewRoutePath(Object configuration) async {}

  @override
  Future<bool> popRoute() async {
    popCalls++;
    return false;
  }
}

void main() {
  testWidgets('pageBuilder is lazy and page state persists', (tester) async {
    final controller = AppToolboxController();
    var pageBuilds = 0;

    await tester.pumpWidget(
      buildToolbox(
        controller: controller,
        pageBuilder: (context, controller) {
          pageBuilds++;
          return const Scaffold(body: Text('toolbox'));
        },
      ),
    );
    expect(pageBuilds, 0);

    controller.open();
    await tester.pump();
    expect(pageBuilds, 1);

    controller.close();
    await tester.pump();
    controller.open();
    await tester.pump();
    expect(pageBuilds, 1);

    controller.dispose();
  });

  testWidgets('pageKey resets the persistent page host', (tester) async {
    final controller = AppToolboxController();
    var pageBuilds = 0;

    Widget page(BuildContext context, AppToolboxController controller) {
      pageBuilds++;
      return const Scaffold(body: Text('toolbox'));
    }

    await tester.pumpWidget(
      buildToolbox(
        controller: controller,
        pageKey: const ValueKey('first'),
        pageBuilder: page,
      ),
    );
    controller.open();
    await tester.pump();
    expect(pageBuilds, 1);

    await tester.pumpWidget(
      buildToolbox(
        controller: controller,
        pageKey: const ValueKey('second'),
        pageBuilder: page,
      ),
    );
    expect(pageBuilds, 2);

    controller.dispose();
  });

  testWidgets('controller replacement does not reuse the old page', (
    tester,
  ) async {
    final first = AppToolboxController();
    final second = AppToolboxController();
    final pages = <AppToolboxController>[];

    Widget page(BuildContext context, AppToolboxController controller) {
      pages.add(controller);
      return Scaffold(body: Text(controller == second ? 'second' : 'first'));
    }

    await tester.pumpWidget(buildToolbox(controller: first, pageBuilder: page));
    first.open();
    await tester.pump();
    expect(find.text('first'), findsOneWidget);

    await tester.pumpWidget(
      buildToolbox(controller: second, pageBuilder: page),
    );
    expect(find.text('first'), findsNothing);

    second.open();
    await tester.pump();
    expect(find.text('second'), findsOneWidget);
    expect(pages, [first, second]);

    first.dispose();
    second.dispose();
  });

  testWidgets('external controller is the source of truth', (tester) async {
    final controller = AppToolboxController(
      registry: AppToolboxRegistry(
        actions: [
          AppToolboxAction(id: 'owned', title: 'Owned', execute: () {}),
        ],
      ),
    );
    final widgetRegistry = AppToolboxRegistry(
      actions: [
        AppToolboxAction(id: 'widget', title: 'Widget', execute: () {}),
      ],
    );

    await tester.pumpWidget(
      buildToolbox(
        controller: controller,
        registry: widgetRegistry,
        policy: const AppToolboxPolicy(allowActions: false),
        pageBuilder: (context, controller) => Scaffold(
          body: Text(
            '${controller.registry.actions.single.title}:${controller.policy.allowActions}',
          ),
        ),
      ),
    );
    controller.open();
    await tester.pump();

    expect(find.text('Owned:true'), findsOneWidget);
    expect(find.text('Widget:false'), findsNothing);

    controller.dispose();
  });

  testWidgets('internal registry changes replace the owned controller', (
    tester,
  ) async {
    final firstRegistry = AppToolboxRegistry(
      actions: [AppToolboxAction(id: 'first', title: 'First', execute: () {})],
    );
    final secondRegistry = AppToolboxRegistry(
      actions: [
        AppToolboxAction(id: 'second', title: 'Second', execute: () {}),
      ],
    );

    Widget page(BuildContext context, AppToolboxController controller) {
      return Scaffold(body: Text(controller.registry.actions.single.title));
    }

    await tester.pumpWidget(
      buildToolbox(registry: firstRegistry, pageBuilder: page),
    );
    await tester.tap(find.byKey(const ValueKey('open')));
    await tester.pump();
    expect(find.text('First'), findsOneWidget);

    await tester.pumpWidget(
      buildToolbox(registry: secondRegistry, pageBuilder: page),
    );
    await tester.tap(find.byKey(const ValueKey('open')));
    await tester.pump();
    expect(find.text('Second'), findsOneWidget);
  });

  testWidgets('routerless system back closes the toolbox first', (
    tester,
  ) async {
    final controller = AppToolboxController();

    await tester.pumpWidget(
      buildToolbox(
        controller: controller,
        pageBuilder: (context, controller) =>
            const Scaffold(body: Text('toolbox')),
      ),
    );
    controller.open();
    await tester.pump();

    expect(await WidgetsBinding.instance.handlePopRoute(), isTrue);
    await tester.pump();
    expect(controller.isOpen, isFalse);

    controller.dispose();
  });

  testWidgets('router back closes the toolbox before the router delegate', (
    tester,
  ) async {
    final controller = AppToolboxController();
    final delegate = _TestRouterDelegate(
      AppToolbox(
        controller: controller,
        triggerBuilder: (context, open) => IconButton(
          key: const ValueKey('open'),
          onPressed: open,
          icon: const Icon(Icons.build),
        ),
        pageBuilder: (context, controller) =>
            const Scaffold(body: Text('toolbox')),
        child: const Scaffold(body: Text('application')),
      ),
    );

    await tester.pumpWidget(
      MaterialApp.router(
        routerConfig: RouterConfig<Object>(
          routerDelegate: delegate,
          backButtonDispatcher: RootBackButtonDispatcher(),
        ),
      ),
    );
    controller.open();
    await tester.pump();

    expect(await WidgetsBinding.instance.handlePopRoute(), isTrue);
    await tester.pump();
    expect(controller.isOpen, isFalse);
    expect(delegate.popCalls, 0);

    controller.dispose();
    delegate.dispose();
  });

  testWidgets('dismissible barrier closes the toolbox', (tester) async {
    final controller = AppToolboxController();

    await tester.pumpWidget(
      buildToolbox(
        controller: controller,
        dismissOnBarrierTap: true,
        pageBuilder: (context, controller) =>
            const IgnorePointer(ignoring: true, child: Text('toolbox')),
      ),
    );
    controller.open();
    await tester.pump();

    await tester.tap(
      find.byWidgetPredicate(
        (widget) => widget is ModalBarrier && widget.dismissible,
      ),
    );
    await tester.pump();
    expect(controller.isOpen, isFalse);

    controller.dispose();
  });

  testWidgets('page creation errors use the configured fallback', (
    tester,
  ) async {
    final controller = AppToolboxController();
    var errors = 0;

    await tester.pumpWidget(
      buildToolbox(
        controller: controller,
        onError: (_, _) => errors++,
        errorBuilder: (context, error, stackTrace, controller) =>
            const Text('fallback'),
        pageBuilder: (context, controller) {
          throw StateError('page failed');
        },
      ),
    );
    controller.open();
    await tester.pump();

    expect(find.text('fallback'), findsOneWidget);
    expect(errors, 1);

    controller.dispose();
  });
}
