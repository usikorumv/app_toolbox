# Migration to 0.3.0

The existing `triggerBuilder`, `pageBuilder`, and controller methods remain
compatible.

Position storage writes versioned normalized records in `0.3.0`. Existing
absolute records are still accepted through `AppToolboxPosition` with
`normalized: false` and are resolved against the current viewport.

New optional configuration includes `showBarrier`, `barrierColor`,
`dismissOnBarrierTap`, `dragEnabled`, `snapEnabled`, and
`dragHandleBuilder`. Existing `draggable` and `snapToEdge` values continue to
work as fallbacks.

Actions can now use `timeout`, `requiresConfirmation`, and controller
callbacks for started, completed, and failed execution.

# Migration to 1.0.0

The package now targets Dart `^3.12.2` and Flutter `>=3.44.4`.

`publish_to: none` is no longer used because the package is intended for
public publication.

## Controller and actions

Action lifecycle callbacks now start after confirmation succeeds. A timeout
returns `false` and reports failure, but the underlying future is not cancelled.
The action remains running and cannot be started again until that future
completes. Controllers suppress notifications and callbacks after disposal.

Registry IDs must be non-empty and unique within snapshots, actions, and
panels. Invalid registries fail fast when a controller is created.

## Page lifecycle

Toolbox pages are created lazily on first open and remain mounted between
open/close transitions. Set `pageKey` when the host needs to explicitly reset
the persistent page state.

Changing an external controller recreates the page host. When `AppToolbox`
owns its controller, changing registry or policy identity creates a new
controller. An external controller remains the source of truth; widget-level
registry and policy values do not override it.

## Position records

Version 0 absolute records and version 1 normalized records remain readable.
New normalized records use version 2 and include `isSnapped`, allowing a
trigger snapped to an edge to stay attached after rotation or resize.

Position restoration now respects all safe-area insets. Position storage reads
ignore stale results and writes are serialized.
