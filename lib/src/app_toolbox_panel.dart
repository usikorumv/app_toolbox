import 'package:app_toolbox/src/app_toolbox_controller.dart';
import 'package:flutter/widgets.dart';

/// Builds a panel section with access to the toolbox [controller].
typedef AppToolboxPanelBuilder =
    Widget Function(BuildContext context, AppToolboxController controller);

/// A page or section that the host toolbox page can present.
class AppToolboxPanel {
  /// Creates a panel definition.
  const AppToolboxPanel({
    required this.id,
    required this.title,
    required this.builder,
  });

  /// Stable identifier for this panel.
  final String id;

  /// Human-readable panel title.
  final String title;

  /// Builds the panel using the toolbox controller.
  final AppToolboxPanelBuilder builder;
}
