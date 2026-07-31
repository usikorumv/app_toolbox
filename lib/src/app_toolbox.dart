import 'dart:async';
import 'package:app_toolbox/src/app_toolbox_controller.dart';
import 'package:app_toolbox/src/app_toolbox_position.dart';
import 'package:app_toolbox/src/app_toolbox_position_storage.dart';
import 'package:app_toolbox/src/app_toolbox_registry.dart';
import 'package:flutter/material.dart';

typedef AppToolboxTriggerBuilder =
    Widget Function(BuildContext context, VoidCallback open);

typedef AppToolboxPageBuilder =
    Widget Function(BuildContext context, AppToolboxController controller);

class AppToolbox extends StatefulWidget {
  const AppToolbox({
    required this.child,
    required this.triggerBuilder,
    required this.pageBuilder,
    super.key,
    this.enabled = true,
    this.controller,
    this.registry = const AppToolboxRegistry(),
    this.positionStorage,
    this.triggerSemanticsLabel = 'Open app toolbox',
    this.triggerSize = const Size(48, 48),
    this.edgePadding = 12,
  });

  final Widget child;
  final bool enabled;
  final AppToolboxTriggerBuilder triggerBuilder;
  final AppToolboxPageBuilder pageBuilder;
  final AppToolboxController? controller;
  final AppToolboxRegistry registry;
  final AppToolboxPositionStorage? positionStorage;
  final String? triggerSemanticsLabel;
  final Size triggerSize;
  final double edgePadding;

  @override
  State<AppToolbox> createState() => _AppToolboxState();
}

class _AppToolboxState extends State<AppToolbox> {
  late AppToolboxController _controller;
  Offset? _position;
  bool _storageLoaded = false;

  @override
  void initState() {
    super.initState();
    _controller =
        widget.controller ?? AppToolboxController(registry: widget.registry);
    _controller.addListener(_handleControllerChanged);
    _loadPosition();
  }

  @override
  void didUpdateWidget(covariant AppToolbox oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller == widget.controller) {
      return;
    }
    _controller.removeListener(_handleControllerChanged);
    if (widget.controller == null) {
      _controller = AppToolboxController(registry: widget.registry);
    } else {
      _controller = widget.controller!;
    }
    _controller.addListener(_handleControllerChanged);
  }

  @override
  void dispose() {
    _controller.removeListener(_handleControllerChanged);
    if (widget.controller == null) {
      _controller.dispose();
    }
    super.dispose();
  }

  Future<void> _loadPosition() async {
    final saved = await widget.positionStorage?.read();
    if (!mounted) {
      return;
    }
    setState(() {
      _storageLoaded = true;
      if (saved != null) {
        _position = saved.offset;
      }
    });
  }

  void _handleControllerChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) {
      return widget.child;
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final mediaQuery = MediaQuery.of(context);
        final size = constraints.biggest;
        final position = _resolvePosition(size, mediaQuery.viewPadding);

        return Stack(
          fit: StackFit.expand,
          children: [
            widget.child,
            if (_controller.isOpen)
              Positioned.fill(
                child: Overlay(
                  initialEntries: [
                    OverlayEntry(
                      builder: (overlayContext) => PopScope<void>(
                        canPop: false,
                        onPopInvokedWithResult: (didPop, _) {
                          if (!didPop) {
                            _controller.close();
                          }
                        },
                        child: Material(
                          color: Colors.transparent,
                          child: widget.pageBuilder(
                            overlayContext,
                            _controller,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              )
            else
              Positioned(
                left: position.dx,
                top: position.dy,
                width: widget.triggerSize.width,
                height: widget.triggerSize.height,
                child: _buildTrigger(context, position, size, mediaQuery),
              ),
          ],
        );
      },
    );
  }

  Widget _buildTrigger(
    BuildContext context,
    Offset position,
    Size size,
    MediaQueryData mediaQuery,
  ) {
    final trigger = Semantics(
      button: true,
      label: widget.triggerSemanticsLabel,
      child: widget.triggerBuilder(context, _controller.open),
    );

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onPanStart: (_) {},
      onPanUpdate: (details) {
        setState(() {
          _position = _clamp(
            (_position ?? position) + details.delta,
            size,
            mediaQuery.viewPadding,
          );
        });
      },
      onPanEnd: (_) {
        final snapped = _snap(
          _position ?? position,
          size,
          mediaQuery.viewPadding,
        );
        setState(() => _position = snapped);
        unawaited(
          widget.positionStorage?.write(AppToolboxPosition.fromOffset(snapped)),
        );
      },
      child: trigger,
    );
  }

  Offset _resolvePosition(Size size, EdgeInsets viewPadding) {
    final resolved = _clamp(
      _position ??
          Offset(
            size.width - widget.triggerSize.width - widget.edgePadding,
            viewPadding.top + widget.edgePadding,
          ),
      size,
      viewPadding,
    );
    if (_position != resolved && (_storageLoaded || _position == null)) {
      _position = resolved;
    }
    return resolved;
  }

  Offset _snap(Offset position, Size size, EdgeInsets viewPadding) {
    final centerX = position.dx + widget.triggerSize.width / 2;
    final left = centerX < size.width / 2;
    return _clamp(
      Offset(
        left
            ? widget.edgePadding
            : size.width - widget.triggerSize.width - widget.edgePadding,
        position.dy,
      ),
      size,
      viewPadding,
    );
  }

  Offset _clamp(Offset position, Size size, EdgeInsets viewPadding) {
    final minX = widget.edgePadding;
    final maxX = size.width - widget.triggerSize.width - widget.edgePadding;
    final minY = viewPadding.top + widget.edgePadding;
    final maxY =
        size.height -
        viewPadding.bottom -
        widget.triggerSize.height -
        widget.edgePadding;

    return Offset(position.dx.clamp(minX, maxX), position.dy.clamp(minY, maxY));
  }
}
