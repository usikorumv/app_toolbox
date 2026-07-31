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
