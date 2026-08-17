import 'dart:async';

import 'package:app_toolbox/src/app_toolbox_action.dart';
import 'package:app_toolbox/src/app_toolbox_policy.dart';
import 'package:app_toolbox/src/app_toolbox_registry.dart';
import 'package:flutter/foundation.dart';

/// Coordinates toolbox visibility and registered action execution.
///
/// An [AppToolbox] creates and owns a controller when one is not supplied.
/// External controllers are owned and disposed by their caller.
class AppToolboxController extends ChangeNotifier {
  /// Creates a controller for [registry] using [policy].
  ///
  /// Registry identifiers are validated and must be non-empty and unique
  /// within their respective collection.
  AppToolboxController({
    this.registry = const AppToolboxRegistry(),
    this.policy = const AppToolboxPolicy(),
    this.onActionError,
    this.onActionStarted,
    this.onActionCompleted,
    this.onActionFailed,
  }) {
    _validateRegistry(registry);
  }

  /// Definitions available to the host toolbox page.
  final AppToolboxRegistry registry;

  /// Runtime visibility and execution policy.
  final AppToolboxPolicy policy;

  /// Called when an action reports an execution error.
  final void Function(String id, Object error, StackTrace stackTrace)?
  onActionError;

  /// Called immediately before an approved action starts executing.
  final void Function(String id)? onActionStarted;

  /// Called when an action completes before its timeout.
  final void Function(String id)? onActionCompleted;

  /// Called when confirmation or execution fails, including timeout.
  final void Function(String id, Object error, StackTrace stackTrace)?
  onActionFailed;
  bool _isOpen = false;
  final Map<String, _ActionRun> _runningActions = <String, _ActionRun>{};
  bool _disposed = false;

  /// Whether the toolbox page is currently open.
  bool get isOpen => _isOpen;

  /// Returns whether the action is still executing, including after timeout
  /// while the underlying future is completing.
  bool isActionRunning(String id) => _runningActions.containsKey(id);

  /// Actions enabled by both the action and visibility policy.
  Iterable<AppToolboxAction> get visibleActions => registry.actions.where(
    (action) => action.enabled && _canSeeAction(action),
  );

  /// Opens the toolbox when [AppToolboxPolicy.canOpen] allows it.
  void open() {
    if (_disposed || _isOpen) {
      return;
    }
    try {
      if (!policy.canOpen()) {
        return;
      }
    } catch (_) {
      return;
    }
    _isOpen = true;
    _notifyListeners();
  }

  /// Closes the toolbox page.
  void close() {
    if (_disposed || !_isOpen) {
      return;
    }
    _isOpen = false;
    _notifyListeners();
  }

  /// Toggles the toolbox page.
  void toggle() {
    _isOpen ? close() : open();
  }

  /// Executes the action identified by [id].
  ///
  /// Returns false when the action is unavailable, denied, cancelled,
  /// failed, or times out. A timeout does not cancel the underlying future;
  /// [isActionRunning] remains true until that future completes.
  Future<bool> runAction(String id) async {
    if (_disposed) {
      return false;
    }
    final action = _findAction(id);
    if (action == null ||
        !action.enabled ||
        !policy.allowActions ||
        !_canSeeAction(action)) {
      return false;
    }
    try {
      if (!policy.canExecuteAction(action) || _runningActions.containsKey(id)) {
        return false;
      }
    } catch (_) {
      return false;
    }

    final run = _ActionRun(id);
    _runningActions[id] = run;
    _notifyListeners();
    try {
      if (action.requiresConfirmation) {
        final confirm = action.confirm;
        if (confirm == null || !await confirm()) {
          return false;
        }
      }
      if (_disposed) {
        return false;
      }
      _safeActionCallback(() => onActionStarted?.call(id));

      final execution = Future<void>.sync(action.execute);
      run.execution = execution;
      unawaited(_observeExecution(run, execution));

      final timeout = action.timeout;
      if (timeout == null) {
        await execution;
      } else {
        try {
          await execution.timeout(timeout);
        } on TimeoutException catch (error, stackTrace) {
          run.timedOut = true;
          _reportActionFailure(run, error, stackTrace);
          return false;
        }
      }
      return true;
    } catch (error, stackTrace) {
      if (run.execution == null) {
        _reportActionFailure(run, error, stackTrace);
      }
      return false;
    } finally {
      if (run.execution == null) {
        _finishRun(run);
      }
    }
  }

  Future<void> _observeExecution(_ActionRun run, Future<void> execution) async {
    try {
      await execution;
      if (!run.timedOut && !run.reported && !_disposed) {
        run.reported = true;
        _safeActionCallback(() => onActionCompleted?.call(run.id));
      }
    } catch (error, stackTrace) {
      if (!run.timedOut && !run.reported) {
        _reportActionFailure(run, error, stackTrace);
      }
    } finally {
      _finishRun(run);
    }
  }

  void _reportActionFailure(
    _ActionRun run,
    Object error,
    StackTrace stackTrace,
  ) {
    if (run.reported || _disposed) {
      return;
    }
    run.reported = true;
    _safeActionCallback(() => onActionFailed?.call(run.id, error, stackTrace));
    _safeActionError(run.id, error, stackTrace);
  }

  void _safeActionError(String id, Object error, StackTrace stackTrace) {
    try {
      onActionError?.call(id, error, stackTrace);
    } catch (_) {
      // Action error reporting must not affect the host application.
    }
  }

  void _finishRun(_ActionRun run) {
    if (identical(_runningActions[run.id], run)) {
      _runningActions.remove(run.id);
      _notifyListeners();
    }
  }

  void _notifyListeners() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  void _validateRegistry(AppToolboxRegistry value) {
    _validateIds('snapshot', value.snapshots.map((item) => item.id));
    _validateIds('action', value.actions.map((item) => item.id));
    _validateIds('panel', value.panels.map((item) => item.id));
  }

  void _validateIds(String type, Iterable<String> ids) {
    final seen = <String>{};
    for (final id in ids) {
      if (id.trim().isEmpty) {
        throw ArgumentError.value(id, '$type id', 'must not be empty');
      }
      if (!seen.add(id)) {
        throw ArgumentError.value(id, '$type id', 'must be unique');
      }
    }
  }

  bool _canSeeAction(AppToolboxAction action) {
    try {
      return policy.canSeeAction(action);
    } catch (_) {
      return false;
    }
  }

  void _safeActionCallback(VoidCallback callback) {
    try {
      callback();
    } catch (_) {
      // Toolbox callbacks must not affect the host application.
    }
  }

  AppToolboxAction? _findAction(String id) {
    for (final action in registry.actions) {
      if (action.id == id) {
        return action;
      }
    }
    return null;
  }

  @override
  void dispose() {
    if (_disposed) {
      return;
    }
    _disposed = true;
    _isOpen = false;
    _runningActions.clear();
    super.dispose();
  }
}

class _ActionRun {
  _ActionRun(this.id);

  final String id;
  Future<void>? execution;
  bool timedOut = false;
  bool reported = false;
}
