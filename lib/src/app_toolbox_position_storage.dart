import 'package:app_toolbox/src/app_toolbox_position.dart';

abstract interface class AppToolboxPositionStorage {
  Future<AppToolboxPosition?> read();

  Future<void> write(AppToolboxPosition position);
}
