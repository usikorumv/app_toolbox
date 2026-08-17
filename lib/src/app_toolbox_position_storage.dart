import 'package:app_toolbox/src/app_toolbox_position.dart';

/// Persistence adapter for the draggable trigger position.
abstract interface class AppToolboxPositionStorage {
  /// Reads the last saved position, or null when none exists.
  Future<AppToolboxPosition?> read();

  /// Persists [position].
  Future<void> write(AppToolboxPosition position);
}
