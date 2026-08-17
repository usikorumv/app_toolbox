import 'dart:ui';

/// The side of the available viewport associated with a saved position.
enum AppToolboxAnchor {
  /// The trigger is associated with the left edge.
  left,

  /// The trigger is associated with the right edge.
  right,
}

/// A persisted trigger position.
///
/// [normalized] records store coordinates as viewport fractions. Records with
/// version 0 are absolute legacy records, version 1 is the previous
/// normalized format, and version 2 also preserves whether the trigger was
/// snapped to an edge.
class AppToolboxPosition {
  /// Creates a position record. The default format is an absolute legacy
  /// record.
  const AppToolboxPosition({
    required this.x,
    required this.y,
    this.normalized = false,
    this.version = 0,
    this.anchor = AppToolboxAnchor.right,
    this.isSnapped = false,
  });

  /// Creates a current normalized position record.
  const AppToolboxPosition.normalized({
    required this.x,
    required this.y,
    this.anchor = AppToolboxAnchor.right,
    this.isSnapped = false,
  }) : normalized = true,
       version = 2;

  /// Horizontal coordinate, absolute or normalized according to [normalized].
  final double x;

  /// Vertical coordinate, absolute or normalized according to [normalized].
  final double y;

  /// Whether [x] and [y] are viewport fractions.
  final bool normalized;

  /// Storage format version.
  final int version;

  /// Side associated with the position.
  final AppToolboxAnchor anchor;

  /// Whether the position was snapped to an edge when it was saved.
  final bool isSnapped;

  /// Resolves this record to an absolute offset for [size].
  Offset resolve(Size size) {
    return normalized ? Offset(x * size.width, y * size.height) : offset;
  }

  /// Returns this record as an absolute offset.
  Offset get offset => Offset(x, y);

  /// Creates a legacy absolute position record.
  factory AppToolboxPosition.fromOffset(Offset offset) {
    return AppToolboxPosition(x: offset.dx, y: offset.dy);
  }

  /// Creates a current normalized position record from an absolute offset.
  factory AppToolboxPosition.fromOffsetNormalized(
    Offset offset,
    Size size, {
    bool isSnapped = false,
  }) {
    return AppToolboxPosition.normalized(
      x: size.width == 0 ? 0 : offset.dx / size.width,
      y: size.height == 0 ? 0 : offset.dy / size.height,
      anchor: offset.dx < size.width / 2
          ? AppToolboxAnchor.left
          : AppToolboxAnchor.right,
      isSnapped: isSnapped,
    );
  }
}
