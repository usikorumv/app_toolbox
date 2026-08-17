import 'dart:async';
import 'dart:ui' as ui;

import 'package:app_toolbox/src/app_toolbox_controller.dart';
import 'package:app_toolbox/src/app_toolbox_policy.dart';
import 'package:app_toolbox/src/app_toolbox_position.dart';
import 'package:app_toolbox/src/app_toolbox_position_storage.dart';
import 'package:app_toolbox/src/app_toolbox_registry.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Builds the floating trigger and receives the callback that opens the page.
typedef AppToolboxTriggerBuilder =
    Widget Function(BuildContext context, VoidCallback open);

/// Builds the persistent toolbox page.
typedef AppToolboxPageBuilder =
    Widget Function(BuildContext context, AppToolboxController controller);

/// Builds a fallback page after synchronous page creation failure.
typedef AppToolboxErrorBuilder =
    Widget Function(
      BuildContext context,
      Object error,
      StackTrace stackTrace,
      AppToolboxController controller,
    );

/// Builds a custom drag handle around the trigger.
typedef AppToolboxDragHandleBuilder =
    Widget Function(
      BuildContext context, {
      required Widget child,
      required GestureDragUpdateCallback onUpdate,
      required GestureDragEndCallback onEnd,
    });

/// Adds a configurable runtime toolbox overlay to [child].
///
/// The toolbox page is created lazily on first open and remains mounted while
/// this widget remains mounted. Mounting this widget from
/// `MaterialApp.builder` keeps the toolbox above the app navigator and gives
/// the page a useful overlay context.
class AppToolbox extends StatefulWidget {
  /// Creates a toolbox wrapper.
  const AppToolbox({
    required this.child,
    required this.triggerBuilder,
    required this.pageBuilder,
    super.key,
    this.pageKey,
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

  /// The application content below the toolbox trigger and page.
  final Widget child;

  /// Whether the toolbox is rendered. Disabling it closes an open toolbox.
  final bool enabled;

  /// Builds the floating trigger.
  final AppToolboxTriggerBuilder triggerBuilder;

  /// Builds the toolbox page on first open.
  final AppToolboxPageBuilder pageBuilder;

  /// Optional identity used to explicitly recreate the persistent page.
  final Key? pageKey;

  /// Optional externally owned controller.
  final AppToolboxController? controller;

  /// Definitions used when the widget creates its own controller.
  final AppToolboxRegistry registry;

  /// Optional persistence adapter for the trigger position.
  final AppToolboxPositionStorage? positionStorage;

  /// Policy used when the widget creates its own controller.
  final AppToolboxPolicy policy;

  /// Optional synchronous page creation fallback.
  final AppToolboxErrorBuilder? errorBuilder;

  /// Called after the controller transitions to open.
  final VoidCallback? onOpened;

  /// Called after the controller transitions to closed.
  final VoidCallback? onClosed;

  /// Called for recoverable storage and page creation errors.
  final void Function(Object error, StackTrace stackTrace)? onError;

  /// Called when a drag ends with the resolved position.
  final ValueChanged<AppToolboxPosition>? onPositionChanged;

  /// Accessibility label for the trigger.
  final String? triggerSemanticsLabel;

  /// Layout size reserved for the trigger.
  final Size triggerSize;

  /// Minimum distance between the trigger and the viewport edges.
  final double edgePadding;

  /// Legacy drag switch used when [dragEnabled] is null.
  final bool draggable;

  /// Legacy snap switch used when [snapEnabled] is null.
  final bool snapToEdge;

  /// Whether dragging is enabled.
  final bool? dragEnabled;

  /// Whether edge snapping is enabled.
  final bool? snapEnabled;

  /// Optional custom drag handle builder.
  final AppToolboxDragHandleBuilder? dragHandleBuilder;

  /// Accessibility label for the drag handle.
  final String? dragHandleSemanticsLabel;

  /// Whether to place a modal barrier behind the page.
  final bool showBarrier;

  /// Color of the modal barrier.
  final Color barrierColor;

  /// Whether tapping the barrier closes the page.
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
  int _positionLoadGeneration = 0;
  int _positionStorageGeneration = 0;
  Future<void> _positionWriteQueue = Future<void>.value();
  Size? _lastLayoutSize;
  EdgeInsets? _lastViewPadding;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _controller = _createController();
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
    final controllerChanged = oldWidget.controller != widget.controller;
    final internalConfigurationChanged =
        widget.controller == null &&
        (oldWidget.registry != widget.registry ||
            oldWidget.policy != widget.policy);
    if (controllerChanged || internalConfigurationChanged) {
      _controller.removeListener(_handleControllerChanged);
      if (_ownsController) {
        _controller.dispose();
      }
      _ownsController = widget.controller == null;
      _controller = _createController();
      _controller.addListener(_handleControllerChanged);
      _lastOpenState = _controller.isOpen;
    }
    if (oldWidget.positionStorage != widget.positionStorage) {
      _positionLoadGeneration++;
      _positionStorageGeneration++;
      _position = null;
      _savedPosition = null;
      _userMovedPosition = false;
      unawaited(_loadPosition());
    }
  }

  AppToolboxController _createController() {
    return widget.controller ??
        AppToolboxController(registry: widget.registry, policy: widget.policy);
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
    final generation = ++_positionLoadGeneration;
    final storage = widget.positionStorage;
    try {
      final saved = await storage?.read();
      if (!mounted ||
          generation != _positionLoadGeneration ||
          saved == null ||
          _userMovedPosition) {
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

        return _AppToolboxRootOverlay(
          child: Stack(
            fit: StackFit.expand,
            children: [
              widget.child,
              Positioned.fill(
                child: _AppToolboxOverlayHost(
                  key: _AppToolboxOverlayHostKey(_controller, widget.pageKey),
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
          ),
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
      if (!_userMovedPosition) {
        _positionLoadGeneration++;
      }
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
      final value = AppToolboxPosition.fromOffsetNormalized(
        resolved,
        size,
        isSnapped: snapEnabled,
      );
      _safeCallback(() => widget.onPositionChanged?.call(value));
      unawaited(_writePosition(value));
    }

    if (widget.dragHandleBuilder != null) {
      return Semantics(
        container: true,
        label: dragEnabled ? widget.dragHandleSemanticsLabel : null,
        child: widget.dragHandleBuilder!(
          context,
          child: trigger,
          onUpdate: dragEnabled ? onUpdate : _ignoreDragUpdate,
          onEnd: dragEnabled ? onEnd : _ignoreDragEnd,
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

  void _ignoreDragUpdate(DragUpdateDetails details) {}

  void _ignoreDragEnd(DragEndDetails details) {}

  Future<void> _writePosition(AppToolboxPosition position) async {
    final storage = widget.positionStorage;
    if (storage == null) {
      return;
    }
    final generation = _positionStorageGeneration;
    _positionWriteQueue = _positionWriteQueue.then((_) async {
      if (!mounted || generation != _positionStorageGeneration) {
        return;
      }
      try {
        await storage.write(position);
      } catch (error, stackTrace) {
        _reportError(error, stackTrace);
      }
    });
    await _positionWriteQueue;
  }

  void _reportError(Object error, StackTrace stackTrace) {
    if (!mounted) {
      return;
    }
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
    final layoutChanged =
        _lastLayoutSize != size || _lastViewPadding != viewPadding;
    if (layoutChanged && !_userMovedPosition) {
      _position = null;
    }
    _lastLayoutSize = size;
    _lastViewPadding = viewPadding;
    final savedPosition = _savedPosition;
    final resolved = _clamp(
      _position ??
          (savedPosition == null
              ? null
              : _resolveSavedPosition(savedPosition, size, viewPadding)) ??
          Offset(
            size.width -
                viewPadding.right -
                widget.triggerSize.width -
                widget.edgePadding,
            viewPadding.top + widget.edgePadding,
          ),
      size,
      viewPadding,
    );
    _position ??= resolved;
    return resolved;
  }

  Offset _resolveSavedPosition(
    AppToolboxPosition saved,
    Size size,
    EdgeInsets viewPadding,
  ) {
    final resolved = saved.resolve(size);
    if (!saved.isSnapped || !saved.normalized) {
      return resolved;
    }
    final bounds = _horizontalBounds(size, viewPadding);
    return Offset(
      saved.anchor == AppToolboxAnchor.left ? bounds.min : bounds.max,
      resolved.dy,
    );
  }

  Offset _snap(Offset position, Size size, EdgeInsets viewPadding) {
    final bounds = _horizontalBounds(size, viewPadding);
    final center = bounds.max >= bounds.min
        ? bounds.min + (bounds.max - bounds.min) / 2
        : size.width / 2;
    final left = position.dx + widget.triggerSize.width / 2 < center;
    return _clamp(
      Offset(left ? bounds.min : bounds.max, position.dy),
      size,
      viewPadding,
    );
  }

  Offset _clamp(Offset position, Size size, EdgeInsets viewPadding) {
    final horizontal = _horizontalBounds(size, viewPadding);
    final minY = viewPadding.top + widget.edgePadding;
    final maxY =
        size.height -
        viewPadding.bottom -
        widget.triggerSize.height -
        widget.edgePadding;
    return Offset(
      _clampCoordinate(position.dx, horizontal.min, horizontal.max),
      _clampCoordinate(position.dy, minY, maxY),
    );
  }

  _AxisBounds _horizontalBounds(Size size, EdgeInsets viewPadding) {
    return _AxisBounds(
      viewPadding.left + widget.edgePadding,
      size.width -
          viewPadding.right -
          widget.triggerSize.width -
          widget.edgePadding,
    );
  }

  double _clampCoordinate(double value, double min, double max) {
    if (max < min) {
      return (min + max) / 2;
    }
    return value.clamp(min, max).toDouble();
  }
}

class _AxisBounds {
  const _AxisBounds(this.min, this.max);

  final double min;
  final double max;
}

class _AppToolboxRootOverlay extends StatefulWidget {
  const _AppToolboxRootOverlay({required this.child});

  final Widget child;

  @override
  State<_AppToolboxRootOverlay> createState() => _AppToolboxRootOverlayState();
}

class _AppToolboxRootOverlayState extends State<_AppToolboxRootOverlay> {
  late final OverlayEntry _entry;
  late Widget _child;

  @override
  void initState() {
    super.initState();
    _child = widget.child;
    _entry = OverlayEntry(builder: (_) => _child);
  }

  @override
  void didUpdateWidget(covariant _AppToolboxRootOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    _child = widget.child;
    _entry.markNeedsBuild();
  }

  @override
  Widget build(BuildContext context) {
    return Overlay(initialEntries: <OverlayEntry>[_entry]);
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
    super.key,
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

class _AppToolboxOverlayHostKey extends LocalKey {
  const _AppToolboxOverlayHostKey(this.controller, this.pageKey);

  final AppToolboxController controller;
  final Key? pageKey;

  @override
  bool operator ==(Object other) {
    return other is _AppToolboxOverlayHostKey &&
        identical(other.controller, controller) &&
        other.pageKey == pageKey;
  }

  @override
  int get hashCode => Object.hash(identityHashCode(controller), pageKey);
}

class _AppToolboxOverlayHostState extends State<_AppToolboxOverlayHost> {
  Widget? _page;
  late final _AppToolboxBackObserver _backObserver;

  @override
  void initState() {
    super.initState();
    _backObserver = _AppToolboxBackObserver(
      onPopRoute: _handlePopRoute,
      onExitRequested: _handleExitRequested,
    );
    WidgetsBinding.instance.addObserver(_backObserver);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(_backObserver);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.visible && _page == null) {
      _page = _createPage(context);
    }
    final page = _page;
    _backObserver.visible = widget.visible;
    final router = Router.maybeOf(context);
    final hasRouterBackDispatcher = router?.backButtonDispatcher != null;
    _backObserver.allowDirectBack = !hasRouterBackDispatcher;
    final content = Offstage(
      offstage: !widget.visible,
      child: _PersistentToolboxOverlay(
        child: Stack(
          fit: StackFit.loose,
          children: [
            if (page != null && widget.showBarrier)
              Positioned.fill(
                child: ModalBarrier(
                  color: widget.barrierColor,
                  dismissible: widget.dismissOnBarrierTap,
                  onDismiss: widget.controller.close,
                ),
              ),
            if (page != null) page,
          ],
        ),
      ),
    );

    // BackButtonListener requires both a Router ancestor and a root dispatcher.
    // The host is commonly mounted from MaterialApp.builder, so use the
    // binding-level fallback when either prerequisite is absent.
    if (!hasRouterBackDispatcher) {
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

  Future<bool> _handlePopRoute() async {
    if (!widget.visible) {
      return false;
    }
    widget.controller.close();
    return true;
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

class _AppToolboxBackObserver extends WidgetsBindingObserver {
  _AppToolboxBackObserver({
    required this.onPopRoute,
    required this.onExitRequested,
  });

  final Future<bool> Function() onPopRoute;
  final Future<ui.AppExitResponse> Function() onExitRequested;
  bool visible = false;
  bool allowDirectBack = false;

  @override
  Future<bool> didPopRoute() {
    if (!allowDirectBack) {
      return Future<bool>.value(false);
    }
    return onPopRoute();
  }

  @override
  Future<ui.AppExitResponse> didRequestAppExit() => onExitRequested();

  @override
  bool handleStartBackGesture(PredictiveBackEvent backEvent) {
    return allowDirectBack && visible;
  }

  @override
  void handleCommitBackGesture() {
    if (allowDirectBack && visible) {
      unawaited(onPopRoute());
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
