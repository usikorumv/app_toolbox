import 'package:app_toolbox/src/app_toolbox_action.dart';

/// Runtime policy that controls toolbox visibility and action execution.
class AppToolboxPolicy {
  /// Creates a policy. All operations are allowed by default.
  const AppToolboxPolicy({
    this.canOpen = _alwaysAllowed,
    this.allowActions = true,
    this.canSeeAction = _alwaysAllowedAction,
    this.canExecuteAction = _alwaysAllowedAction,
  });

  /// Returns whether the toolbox trigger may open the toolbox.
  final bool Function() canOpen;

  /// Globally enables or disables registered actions.
  final bool allowActions;

  /// Returns whether an action should be visible on the host page.
  final bool Function(AppToolboxAction action) canSeeAction;

  /// Returns whether an action may be executed.
  final bool Function(AppToolboxAction action) canExecuteAction;

  static bool _alwaysAllowed() => true;

  static bool _alwaysAllowedAction(AppToolboxAction _) => true;
}
