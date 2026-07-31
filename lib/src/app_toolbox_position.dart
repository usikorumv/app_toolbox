import 'dart:ui';

class AppToolboxPosition {
  const AppToolboxPosition({required this.x, required this.y});

  final double x;
  final double y;

  Offset get offset => Offset(x, y);

  factory AppToolboxPosition.fromOffset(Offset offset) {
    return AppToolboxPosition(x: offset.dx, y: offset.dy);
  }
}
