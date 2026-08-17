import 'package:app_toolbox/app_toolbox.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _MemoryPositionStorage implements AppToolboxPositionStorage {
  _MemoryPositionStorage(this.position);

  AppToolboxPosition? position;
  final writes = <AppToolboxPosition>[];

  @override
  Future<AppToolboxPosition?> read() async => position;

  @override
  Future<void> write(AppToolboxPosition value) async {
    writes.add(value);
    position = value;
  }
}

Widget _buildBoxedToolbox({
  required double width,
  required double height,
  EdgeInsets viewPadding = EdgeInsets.zero,
  AppToolboxPositionStorage? positionStorage,
  bool? dragEnabled,
  ValueChanged<AppToolboxPosition>? onPositionChanged,
  AppToolboxDragHandleBuilder? dragHandleBuilder,
}) {
  return MaterialApp(
    home: Align(
      alignment: Alignment.topLeft,
      child: MediaQuery(
        data: MediaQueryData(viewPadding: viewPadding),
        child: SizedBox(
          width: width,
          height: height,
          child: AppToolbox(
            positionStorage: positionStorage,
            dragEnabled: dragEnabled,
            dragHandleBuilder: dragHandleBuilder,
            onPositionChanged: onPositionChanged,
            triggerBuilder: (context, open) => IconButton(
              key: const ValueKey('open'),
              onPressed: open,
              icon: const Icon(Icons.build),
            ),
            pageBuilder: (context, controller) =>
                const Scaffold(body: Text('toolbox')),
            child: const ColoredBox(color: Colors.white),
          ),
        ),
      ),
    ),
  );
}

void main() {
  test('supports legacy and versioned normalized position records', () {
    const legacy = AppToolboxPosition(
      x: 0.25,
      y: 0.5,
      normalized: true,
      version: 1,
    );
    expect(legacy.resolve(const Size(400, 200)), const Offset(100, 100));

    final current = AppToolboxPosition.fromOffsetNormalized(
      const Offset(100, 50),
      const Size(400, 200),
      isSnapped: true,
    );
    expect(current.version, 2);
    expect(current.isSnapped, isTrue);
  });

  testWidgets('respects horizontal and vertical safe-area insets', (
    tester,
  ) async {
    await tester.pumpWidget(
      _buildBoxedToolbox(
        width: 300,
        height: 200,
        viewPadding: const EdgeInsets.fromLTRB(20, 30, 10, 15),
      ),
    );

    final topLeft = tester.getTopLeft(find.byKey(const ValueKey('open')));
    expect(topLeft.dx, 230);
    expect(topLeft.dy, 42);
  });

  testWidgets('re-resolves normalized snapped position after resize', (
    tester,
  ) async {
    final storage = _MemoryPositionStorage(
      const AppToolboxPosition.normalized(
        x: 0.5,
        y: 0.2,
        anchor: AppToolboxAnchor.right,
        isSnapped: true,
      ),
    );

    await tester.pumpWidget(
      _buildBoxedToolbox(width: 300, height: 200, positionStorage: storage),
    );
    await tester.pump();
    expect(tester.getTopLeft(find.byKey(const ValueKey('open'))).dx, 240);

    await tester.pumpWidget(
      _buildBoxedToolbox(width: 500, height: 200, positionStorage: storage),
    );
    expect(tester.getTopLeft(find.byKey(const ValueKey('open'))).dx, 440);
  });

  testWidgets('disabled custom drag handle cannot persist a move', (
    tester,
  ) async {
    var changes = 0;
    await tester.pumpWidget(
      _buildBoxedToolbox(
        width: 300,
        height: 200,
        dragEnabled: false,
        onPositionChanged: (_) => changes++,
        dragHandleBuilder:
            (context, {required child, required onUpdate, required onEnd}) =>
                GestureDetector(
                  key: const ValueKey('handle'),
                  onPanUpdate: onUpdate,
                  onPanEnd: onEnd,
                  child: child,
                ),
      ),
    );

    await tester.drag(
      find.byKey(const ValueKey('handle')),
      const Offset(80, 40),
    );
    await tester.pump();
    expect(changes, 0);
  });
}
