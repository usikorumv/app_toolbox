import 'package:app_toolbox/src/app_toolbox_action.dart';
import 'package:app_toolbox/src/app_toolbox_panel.dart';
import 'package:app_toolbox/src/app_toolbox_snapshot.dart';

class AppToolboxRegistry {
  const AppToolboxRegistry({
    this.snapshots = const [],
    this.actions = const [],
    this.panels = const [],
  });

  final List<AppToolboxSnapshot> snapshots;
  final List<AppToolboxAction> actions;
  final List<AppToolboxPanel> panels;
}
