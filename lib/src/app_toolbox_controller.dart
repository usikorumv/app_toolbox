import 'dart:async';

import 'package:app_toolbox/src/app_toolbox_action.dart';
import 'package:app_toolbox/src/app_toolbox_policy.dart';
import 'package:app_toolbox/src/app_toolbox_registry.dart';
import 'package:flutter/foundation.dart';

class AppToolboxController extends ChangeNotifier {
  AppToolboxController({
    this.registry = const AppToolboxRegistry(),
    this.policy = const AppToolboxPolicy(),
    this.onActionError,
    this.onActionStarted,
    this.onActionCompleted,
    this.onActionFailed,
  });

  final AppToolboxRegistry registry;
  final AppToolboxPolicy policy;
  final void Function(String id, Object error, StackTrace stackTrace)?
  onActionError;
  final void Function(String id)? onActionStarted;
  final void Function(String id)? onActionCompleted;
  final void Function(String id, Object error, StackTrace stackTrace)?
  onActionFailed;
  bool _isOpen = false;
  final Set<String> _runningActions = <String>{};

  bool get isOpen => _isOpen;

  bool isActionRunning(String id) => _runningActions.contains(id);

  Iterable<AppToolboxAction> get visibleActions => registry.actions.where(
    (action) => action.enabled && _canSeeAction(action),
  );

  void open() {
    if (_isOpen) {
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
    notifyListeners();
  }

  void close() {
    if (!_isOpen) {
      return;
    }
    _isOpen = false;
    notifyListeners();
  }

  void toggle() {
    _isOpen ? close() : open();
  }

  Future<bool> runAction(String id) async {
    final action = _findAction(id);
    if (action == null ||
        !action.enabled ||
        !policy.allowActions ||
        !_canSeeAction(action)) {
      return false;
    }
    try {
      if (!policy.canExecuteAction(action) || !_runningActions.add(id)) {
        return false;
      }
    } catch (_) {
      return false;
    }
    notifyListeners();
    _safeActionCallback(() => onActionStarted?.call(id));
    try {
      if (action.requiresConfirmation) {
        final confirm = action.confirm;
        if (confirm == null || !await confirm()) {
          return false;
        }
      }
      final execution = Future<void>.sync(action.execute);
      final timeout = action.timeout;
      if (timeout == null) {
        await execution;
      } else {
        await execution.timeout(timeout);
      }
      _safeActionCallback(() => onActionCompleted?.call(id));
      return true;
    } catch (error, stackTrace) {
      _safeActionCallback(() => onActionFailed?.call(id, error, stackTrace));
      try {
        onActionError?.call(id, error, stackTrace);
      } catch (_) {
        // Action error reporting must not affect the host application.
      }
      return false;
    } finally {
      _runningActions.remove(id);
      notifyListeners();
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
}
