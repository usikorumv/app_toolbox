import 'package:app_toolbox/src/app_toolbox_controller.dart';
import 'package:flutter/widgets.dart';

typedef AppToolboxPanelBuilder =
    Widget Function(BuildContext context, AppToolboxController controller);

class AppToolboxPanel {
  const AppToolboxPanel({
    required this.id,
    required this.title,
    required this.builder,
  });

  final String id;
  final String title;
  final AppToolboxPanelBuilder builder;
}
