import 'dart:async';
import 'dart:ui' as ui;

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

typedef AppToolboxDragHandleBuilder =
    Widget Function(
      BuildContext context, {
      required Widget child,
      required GestureDragUpdateCallback onUpdate,
      required GestureDragEndCallback onEnd,
    });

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
    this.dragEnabled,
    this.snapEnabled,
    this.dragHandleBuilder,
    this.dragHandleSemanticsLabel = 'Move app toolbox',
    this.showBarrier = true,
    this.barrierColor = const Color(0x8A000000),
    this.dismissOnBarrierTap = false,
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
  final bool? dragEnabled;
  final bool? snapEnabled;
  final AppToolboxDragHandleBuilder? dragHandleBuilder;
  final String? dragHandleSemanticsLabel;
  final bool showBarrier;
  final Color barrierColor;
  final bool dismissOnBarrierTap;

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
      if (!mounted || saved == null || _userMovedPosition) {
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
            Positioned.fill(
              child: _AppToolboxOverlayHost(
                visible: _controller.isOpen,
                controller: _controller,
                pageBuilder: widget.pageBuilder,
                errorBuilder: widget.errorBuilder,
                onError: widget.onError,
                showBarrier: widget.showBarrier,
                barrierColor: widget.barrierColor,
                dismissOnBarrierTap: widget.dismissOnBarrierTap,
              ),
            ),
            if (!_controller.isOpen)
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
    final dragEnabled = widget.dragEnabled ?? widget.draggable;
    final snapEnabled = widget.snapEnabled ?? widget.snapToEdge;
    void onUpdate(DragUpdateDetails details) {
      _userMovedPosition = true;
      setState(() {
        _position = _clamp(
          (_position ?? position) + details.delta,
          size,
          mediaQuery.viewPadding,
        );
      });
    }

    void onEnd(DragEndDetails _) {
      final current = _position ?? position;
      final resolved = snapEnabled
          ? _snap(current, size, mediaQuery.viewPadding)
          : current;
      setState(() => _position = resolved);
      final value = AppToolboxPosition.fromOffsetNormalized(resolved, size);
      _safeCallback(() => widget.onPositionChanged?.call(value));
      unawaited(_writePosition(value));
    }

    if (widget.dragHandleBuilder != null) {
      return Semantics(
        container: true,
        label: widget.dragHandleSemanticsLabel,
        child: widget.dragHandleBuilder!(
          context,
          child: trigger,
          onUpdate: onUpdate,
          onEnd: onEnd,
        ),
      );
    }
    return Semantics(
      container: true,
      label: dragEnabled ? widget.dragHandleSemanticsLabel : null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onPanUpdate: dragEnabled ? onUpdate : null,
        onPanEnd: dragEnabled ? onEnd : null,
        child: trigger,
      ),
    );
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
      // Toolbox callbacks must not affect the host application.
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
    final left = position.dx + widget.triggerSize.width / 2 < size.width / 2;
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

class _AppToolboxOverlayHost extends StatefulWidget {
  const _AppToolboxOverlayHost({
    required this.visible,
    required this.controller,
    required this.pageBuilder,
    required this.errorBuilder,
    required this.onError,
    required this.showBarrier,
    required this.barrierColor,
    required this.dismissOnBarrierTap,
  });

  final bool visible;
  final AppToolboxController controller;
  final AppToolboxPageBuilder pageBuilder;
  final AppToolboxErrorBuilder? errorBuilder;
  final void Function(Object error, StackTrace stackTrace)? onError;
  final bool showBarrier;
  final Color barrierColor;
  final bool dismissOnBarrierTap;

  @override
  State<_AppToolboxOverlayHost> createState() => _AppToolboxOverlayHostState();
}

class _AppToolboxOverlayHostState extends State<_AppToolboxOverlayHost> {
  Widget? _page;
  late final AppLifecycleListener _lifecycleListener;

  @override
  void initState() {
    super.initState();
    _lifecycleListener = AppLifecycleListener(
      onExitRequested: _handleExitRequested,
    );
  }

  @override
  void dispose() {
    _lifecycleListener.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final page = _page ??= _createPage(context);
    final content = Offstage(
      offstage: !widget.visible,
      child: _PersistentToolboxOverlay(
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (widget.showBarrier)
              ModalBarrier(
                color: widget.barrierColor,
                dismissible: widget.dismissOnBarrierTap,
                onDismiss: widget.controller.close,
              ),
            page,
          ],
        ),
      ),
    );

    // BackButtonListener is only valid below a Router. The host is commonly
    // mounted from MaterialApp.builder, so use the platform exit callback as
    // the router-independent fallback instead of asserting during startup.
    if (Router.maybeOf(context) == null) {
      return content;
    }
    return BackButtonListener(
      onBackButtonPressed: () async {
        if (!widget.visible) {
          return false;
        }
        widget.controller.close();
        return true;
      },
      child: content,
    );
  }

  Future<ui.AppExitResponse> _handleExitRequested() async {
    if (!widget.visible) {
      return ui.AppExitResponse.exit;
    }
    widget.controller.close();
    return ui.AppExitResponse.cancel;
  }

  Widget _createPage(BuildContext context) {
    try {
      return Material(
        color: Colors.transparent,
        child: widget.pageBuilder(context, widget.controller),
      );
    } catch (error, stackTrace) {
      try {
        widget.onError?.call(error, stackTrace);
      } catch (_) {}
      final errorBuilder = widget.errorBuilder;
      if (errorBuilder != null) {
        try {
          return errorBuilder(context, error, stackTrace, widget.controller);
        } catch (fallbackError, fallbackStackTrace) {
          try {
            widget.onError?.call(fallbackError, fallbackStackTrace);
          } catch (_) {}
        }
      }
      return _DefaultErrorPage(onClose: widget.controller.close);
    }
  }
}

class _PersistentToolboxOverlay extends StatefulWidget {
  const _PersistentToolboxOverlay({required this.child});

  final Widget child;

  @override
  State<_PersistentToolboxOverlay> createState() =>
      _PersistentToolboxOverlayState();
}

class _PersistentToolboxOverlayState extends State<_PersistentToolboxOverlay> {
  late final OverlayEntry _entry;
  late Widget _child;

  @override
  void initState() {
    super.initState();
    _child = widget.child;
    _entry = OverlayEntry(builder: (_) => _child);
  }

  @override
  void didUpdateWidget(covariant _PersistentToolboxOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    _child = widget.child;
    _entry.markNeedsBuild();
  }

  @override
  Widget build(BuildContext context) {
    return Overlay(initialEntries: <OverlayEntry>[_entry]);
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
