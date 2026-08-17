# app_toolbox

`app_toolbox` is a reusable Flutter runtime toolbox overlay for diagnostics,
support controls, QA actions, and internal developer tools. It provides a
floating trigger, drag and snap behavior, a persistent overlay page, access
policies, action lifecycle hooks, and position persistence.

It does not impose a router, state manager, logger, service locator, or design
system. The host application owns the toolbox page and registers its own
snapshots, actions, and panels.

## Install

```bash
flutter pub add app_toolbox
```

## Quick start

Mount the toolbox from `MaterialApp.builder` when the page should live above
the app navigator and use overlay-based widgets such as tooltips:

```dart
MaterialApp(
  builder: (context, child) {
    return AppToolbox(
      child: child ?? const SizedBox.shrink(),
      triggerBuilder: (context, open) => IconButton(
        tooltip: 'Open toolbox',
        onPressed: open,
        icon: const Icon(Icons.build_outlined),
      ),
      pageBuilder: (context, controller) => ToolboxPage(
        controller: controller,
      ),
    );
  },
  home: const HomePage(),
)
```

The `example/` directory contains a runnable application with actions,
snapshots, panels, a memory position storage adapter, and a persistent page.

## Registry and actions

```dart
final registry = AppToolboxRegistry(
  snapshots: [
    AppToolboxSnapshot(
      id: 'build',
      title: 'Build',
      read: () => const String.fromEnvironment('BUILD_MODE'),
    ),
  ],
  actions: [
    AppToolboxAction(
      id: 'clear-cache',
      title: 'Clear cache',
      requiresConfirmation: true,
      confirm: () => showConfirmationDialog(),
      timeout: const Duration(seconds: 5),
      execute: clearCache,
    ),
  ],
);
```

Action IDs must be non-empty and unique within the registry. A timeout only
limits how long `runAction` waits; Dart futures cannot be cancelled
generically, so the action remains single-flight until its underlying future
finishes.

## Controller and policy

Pass an external `AppToolboxController` when the host needs to open or close
the toolbox programmatically. The caller owns and disposes an external
controller. When no controller is supplied, `AppToolbox` creates one from its
`registry` and `policy` and owns it.

```dart
final controller = AppToolboxController(
  registry: registry,
  policy: AppToolboxPolicy(
    canOpen: () => isSupportBuild,
    canExecuteAction: (action) => userIsAllowed(action.id),
  ),
);

controller.open();
await controller.runAction('clear-cache');
```

`visibleActions` applies both `enabled` and `canSeeAction`. Action lifecycle
callbacks are safe: exceptions thrown by host callbacks do not escape into the
application.

## Persistent page lifecycle

The page is created lazily on first open and remains mounted while the
`AppToolbox` remains mounted. Closing the toolbox hides the page without
destroying its state. Supply `pageKey` to explicitly recreate the page.

Changing the controller recreates the page host. When the widget owns its
controller, changing the `registry` or `policy` identity creates a fresh
controller. When an external controller is supplied, it is the source of
truth; the widget-level registry and policy are not applied to it.

## Position storage

Implement `AppToolboxPositionStorage` to persist the trigger position. New
records are normalized and versioned. Version 0 absolute records and version 1
normalized records remain readable; version 2 records also retain snapped-edge
state.

Writes are serialized and stale asynchronous reads are ignored. Storage
failures are reported through `onError` and do not break the host application.

## Back behavior and barriers

When open, the toolbox handles Back before navigation and closes itself. The
implementation supports Router and routerless trees, including direct system
back requests. Below a `Router` with a `RootBackButtonDispatcher`, it uses
`BackButtonListener`; otherwise it uses the binding-level fallback. This also
means a custom `MaterialApp.router` configuration should provide a root
dispatcher when it wants router-managed Back handling. `showBarrier` and
`dismissOnBarrierTap` control modal blocking and dismissal.

## Error handling

`errorBuilder` handles synchronous errors thrown while the page is initially
created. Errors thrown later while Flutter builds or lays out the returned
widget use Flutter's normal error reporting. Use `onError` for position-storage
and page-creation diagnostics.

## Compatibility

The package targets Flutter `>=3.44.4` and Dart `^3.12.2`, with no native
platform dependencies. See [`MIGRATION.md`](MIGRATION.md) for the 0.3.x to
1.0.0 changes.
