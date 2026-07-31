# app_toolbox

Reusable Flutter runtime toolbox overlay. The package provides a customizable
floating trigger, drag and snap behavior, an overlay page, and explicit
extension points for application snapshots, actions, and panels.

```dart
AppToolbox(
  enabled: true,
  triggerBuilder: (context, open) => MyButton(onPressed: open),
  pageBuilder: (context, controller) => MyToolboxPage(
    controller: controller,
  ),
  child: const App(),
)
```

`app_toolbox` does not depend on a router, state manager, logger, service
locator, design system, or application-specific package. The application owns
the page and explicitly registers any snapshots or actions through
`AppToolboxRegistry`.

The toolbox page is hosted in an internal `Overlay`, so Material tooltips and
other overlay-based widgets work when `AppToolbox` is mounted from
`MaterialApp.builder`.

Version `0.3.0` adds a persistent page host, modal barrier, Back handling,
versioned position records, custom drag handles, and action lifecycle hooks.

Version `0.3.1` fixes startup errors when the host is mounted from
`MaterialApp.builder` without a `Router` ancestor.

Version `0.2.1` fixes late position-storage restoration after the first frame.

Version `0.2.0` adds action policies, duplicate-action protection, safe error
fallbacks, lifecycle callbacks, adaptive position storage, and configurable
drag/snap behavior.
