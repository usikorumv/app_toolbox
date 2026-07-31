import 'dart:ui';

class AppToolboxPosition {
  const AppToolboxPosition({
    required this.x,
    required this.y,
    this.normalized = false,
  });

  const AppToolboxPosition.normalized({required this.x, required this.y})
    : normalized = true;

  final double x;
  final double y;
  final bool normalized;

  Offset resolve(Size size) {
    return normalized ? Offset(x * size.width, y * size.height) : offset;
  }

  Offset get offset => Offset(x, y);

  factory AppToolboxPosition.fromOffset(Offset offset) {
    return AppToolboxPosition(x: offset.dx, y: offset.dy);
  }

  factory AppToolboxPosition.fromOffsetNormalized(Offset offset, Size size) {
    return AppToolboxPosition.normalized(
      x: size.width == 0 ? 0 : offset.dx / size.width,
      y: size.height == 0 ? 0 : offset.dy / size.height,
    );
  }
}
