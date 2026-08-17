import 'package:app_toolbox/src/app_toolbox_action.dart';
import 'package:app_toolbox/src/app_toolbox_panel.dart';
import 'package:app_toolbox/src/app_toolbox_snapshot.dart';

/// Application-owned definitions displayed by a toolbox page.
class AppToolboxRegistry {
  /// Creates a registry of snapshots, actions, and panels.
  ///
  /// IDs must be non-empty and unique within each collection. The controller
  /// validates this contract when it is created.
  const AppToolboxRegistry({
    this.snapshots = const [],
    this.actions = const [],
    this.panels = const [],
  });

  /// Snapshot definitions.
  final List<AppToolboxSnapshot> snapshots;

  /// Action definitions.
  final List<AppToolboxAction> actions;

  /// Panel definitions.
  final List<AppToolboxPanel> panels;
}
