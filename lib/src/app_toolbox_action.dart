import 'dart:async';

/// A user-invokable operation exposed by an app toolbox page.
///
/// [timeout] limits how long [AppToolboxController.runAction] waits for the
/// operation. It does not cancel the underlying future. A timed-out action
/// remains single-flight until that future actually completes.
class AppToolboxAction {
  /// Creates an action with a stable [id] and an [execute] callback.
  const AppToolboxAction({
    required this.id,
    required this.title,
    required this.execute,
    this.description,
    this.enabled = true,
    this.requiresConfirmation = false,
    this.confirm,
    this.timeout,
  });

  /// Stable identifier used to execute and track this action.
  final String id;

  /// Human-readable title displayed by the host toolbox page.
  final String title;

  /// Optional supporting text displayed by the host toolbox page.
  final String? description;

  /// Whether the host page should display and allow this action.
  final bool enabled;

  /// Whether [confirm] must approve the action before execution starts.
  final bool requiresConfirmation;

  /// Optional synchronous or asynchronous confirmation callback.
  final FutureOr<bool> Function()? confirm;

  /// Maximum time to wait for [execute], or null for no timeout.
  final Duration? timeout;

  /// The synchronous or asynchronous operation to invoke.
  final FutureOr<void> Function() execute;
}
