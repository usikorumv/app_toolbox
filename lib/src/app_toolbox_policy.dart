import 'package:app_toolbox/src/app_toolbox_action.dart';

class AppToolboxPolicy {
  const AppToolboxPolicy({
    this.canOpen = _alwaysAllowed,
    this.allowActions = true,
    this.canSeeAction = _alwaysAllowedAction,
    this.canExecuteAction = _alwaysAllowedAction,
  });

  final bool Function() canOpen;
  final bool allowActions;
  final bool Function(AppToolboxAction action) canSeeAction;
  final bool Function(AppToolboxAction action) canExecuteAction;

  static bool _alwaysAllowed() => true;

  static bool _alwaysAllowedAction(AppToolboxAction _) => true;
}
