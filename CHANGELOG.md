## 1.0.0

- Harden action lifecycle, timeout single-flight behavior, and controller disposal.
- Create toolbox pages lazily and add explicit persistent-page reset with `pageKey`.
- Recreate owned configuration safely when registry or policy identity changes.
- Add version 2 normalized position records with snapped-edge restoration.
- Respect all safe-area insets and serialize position-storage writes.
- Add routerless system-back handling, platform regression tests, API docs, and a runnable example.

## 0.3.1

- Fix startup error when the host has no Router ancestor.

## 0.3.0

- Preserve toolbox page state with a persistent overlay host.
- Add modal barrier configuration and toolbox-first Back handling.
- Add versioned normalized position records and custom drag handles.
- Add action visibility, timeout, confirmation, and lifecycle hooks.

## 0.2.1

- Fix late position-storage restoration after the first frame.

## 0.2.0

- Add action policy, confirmation, single-flight execution, and error hooks.
- Add custom page error fallback and safe storage error handling.
- Add lifecycle callbacks, adaptive position persistence, and drag/snap flags.

## 0.1.1

- Host toolbox pages in an internal overlay so tooltip-based widgets work.

## 0.1.0

- Add customizable runtime toolbox overlay for Flutter.
- Add trigger builder, page builder, controller, drag and snap behavior.
- Add optional position storage and explicit registry extension points.
