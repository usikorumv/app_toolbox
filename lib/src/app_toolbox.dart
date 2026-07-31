import 'dart:async';

import 'package:app_toolbox/src/app_toolbox_controller.dart';
import 'package:app_toolbox/src/app_toolbox_policy.dart';
import 'package:app_toolbox/src/app_toolbox_position.dart';
import 'package:app_toolbox/src/app_toolbox_position_storage.dart';
import 'package:app_toolbox/src/app_toolbox_registry.dart';
import 'package:flutter/material.dart';

typedef AppToolboxTriggerBuilder =
    Widget Function(BuildContext context, VoidCallback open);

typedef AppToolboxPageBuilder =
    Widget Function(BuildContext context, AppToolboxController controller);

typedef AppToolboxErrorBuilder =
    Widget Function(
      BuildContext context,
      Object error,
      StackTrace stackTrace,
      AppToolboxController controller,
    );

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
    this.policy = const AppToolboxPolicy(),
    this.errorBuilder,
    this.onOpened,
    this.onClosed,
    this.onError,
    this.onPositionChanged,
    this.triggerSemanticsLabel = 'Open app toolbox',
    this.triggerSize = const Size(48, 48),
    this.edgePadding = 12,
    this.draggable = true,
    this.snapToEdge = true,
  });

  final Widget child;
  final bool enabled;
  final AppToolboxTriggerBuilder triggerBuilder;
  final AppToolboxPageBuilder pageBuilder;
  final AppToolboxController? controller;
  final AppToolboxRegistry registry;
  final AppToolboxPositionStorage? positionStorage;
  final AppToolboxPolicy policy;
  final AppToolboxErrorBuilder? errorBuilder;
  final VoidCallback? onOpened;
  final VoidCallback? onClosed;
  final void Function(Object error, StackTrace stackTrace)? onError;
  final ValueChanged<AppToolboxPosition>? onPositionChanged;
  final String? triggerSemanticsLabel;
  final Size triggerSize;
  final double edgePadding;
  final bool draggable;
  final bool snapToEdge;

  @override
  State<AppToolbox> createState() => _AppToolboxState();
}

class _AppToolboxState extends State<AppToolbox> {
  late AppToolboxController _controller;
  late bool _ownsController;
  Offset? _position;
  AppToolboxPosition? _savedPosition;
  bool _userMovedPosition = false;
  late bool _lastOpenState;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _controller =
        widget.controller ??
        AppToolboxController(registry: widget.registry, policy: widget.policy);
    _controller.addListener(_handleControllerChanged);
    _lastOpenState = _controller.isOpen;
    unawaited(_loadPosition());
  }

  @override
  void didUpdateWidget(covariant AppToolbox oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.enabled && !widget.enabled) {
      _controller.close();
    }
    if (oldWidget.controller != widget.controller) {
      _controller.removeListener(_handleControllerChanged);
      if (_ownsController) {
        _controller.dispose();
      }
      _ownsController = widget.controller == null;
      _controller =
          widget.controller ??
          AppToolboxController(
            registry: widget.registry,
            policy: widget.policy,
          );
      _controller.addListener(_handleControllerChanged);
      _lastOpenState = _controller.isOpen;
    }
    if (oldWidget.positionStorage != widget.positionStorage) {
      _position = null;
      _savedPosition = null;
      _userMovedPosition = false;
      unawaited(_loadPosition());
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_handleControllerChanged);
    if (_ownsController) {
      _controller.dispose();
    }
    super.dispose();
  }

  Future<void> _loadPosition() async {
    try {
      final saved = await widget.positionStorage?.read();
      if (!mounted || saved == null) {
        return;
      }
      if (_userMovedPosition) {
        return;
      }
      setState(() {
        _savedPosition = saved;
        _position = null;
      });
    } catch (error, stackTrace) {
      _reportError(error, stackTrace);
    }
  }

  void _handleControllerChanged() {
    final isOpen = _controller.isOpen;
    if (isOpen != _lastOpenState) {
      _lastOpenState = isOpen;
      _safeCallback(isOpen ? widget.onOpened : widget.onClosed);
    }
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
                          child: _buildPage(overlayContext),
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
      onPanUpdate: widget.draggable
          ? (details) {
              _userMovedPosition = true;
              setState(() {
                _position = _clamp(
                  (_position ?? position) + details.delta,
                  size,
                  mediaQuery.viewPadding,
                );
              });
            }
          : null,
      onPanEnd: widget.draggable
          ? (_) {
              final current = _position ?? position;
              final resolved = widget.snapToEdge
                  ? _snap(current, size, mediaQuery.viewPadding)
                  : current;
              setState(() => _position = resolved);
              final positionValue = AppToolboxPosition.fromOffsetNormalized(
                resolved,
                size,
              );
              _safeCallback(
                () => widget.onPositionChanged?.call(positionValue),
              );
              unawaited(_writePosition(positionValue));
            }
          : null,
      child: trigger,
    );
  }

  Widget _buildPage(BuildContext context) {
    try {
      return widget.pageBuilder(context, _controller);
    } catch (error, stackTrace) {
      _reportError(error, stackTrace);
      final errorBuilder = widget.errorBuilder;
      if (errorBuilder != null) {
        try {
          return errorBuilder(context, error, stackTrace, _controller);
        } catch (fallbackError, fallbackStackTrace) {
          _reportError(fallbackError, fallbackStackTrace);
        }
      }
      return _DefaultErrorPage(onClose: _controller.close);
    }
  }

  Future<void> _writePosition(AppToolboxPosition position) async {
    try {
      await widget.positionStorage?.write(position);
    } catch (error, stackTrace) {
      _reportError(error, stackTrace);
    }
  }

  void _reportError(Object error, StackTrace stackTrace) {
    _safeCallback(() => widget.onError?.call(error, stackTrace));
  }

  void _safeCallback(VoidCallback? callback) {
    if (callback == null) {
      return;
    }
    try {
      callback();
    } catch (_) {
      // Toolbox callbacks must never affect the host application.
    }
  }

  Offset _resolvePosition(Size size, EdgeInsets viewPadding) {
    final resolved = _clamp(
      _position ??
          (_savedPosition?.resolve(size)) ??
          Offset(
            size.width - widget.triggerSize.width - widget.edgePadding,
            viewPadding.top + widget.edgePadding,
          ),
      size,
      viewPadding,
    );
    _position ??= resolved;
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

class _DefaultErrorPage extends StatelessWidget {
  const _DefaultErrorPage({required this.onClose});

  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Close',
          onPressed: onClose,
          icon: const Icon(Icons.close_rounded),
        ),
        title: const Text('Toolbox error'),
      ),
      body: const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text('The toolbox page could not be opened.'),
        ),
      ),
    );
  }
}
