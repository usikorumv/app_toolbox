import 'dart:async';

import 'package:app_toolbox/app_toolbox.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppToolboxController', () {
    test('runs an action and reports completion after execution', () async {
      final lifecycle = <String>[];
      final controller = AppToolboxController(
        registry: AppToolboxRegistry(
          actions: [
            AppToolboxAction(
              id: 'refresh',
              title: 'Refresh',
              execute: () async {},
            ),
          ],
        ),
        onActionStarted: lifecycle.add,
        onActionCompleted: (id) => lifecycle.add('$id:completed'),
      );

      expect(await controller.runAction('refresh'), isTrue);
      expect(lifecycle, ['refresh', 'refresh:completed']);
      expect(controller.isActionRunning('refresh'), isFalse);

      controller.dispose();
    });

    test('host callback exceptions do not break action execution', () async {
      var executions = 0;
      final controller = AppToolboxController(
        registry: AppToolboxRegistry(
          actions: [
            AppToolboxAction(
              id: 'refresh',
              title: 'Refresh',
              execute: () async => executions++,
            ),
          ],
        ),
        onActionStarted: (_) => throw StateError('started callback'),
        onActionCompleted: (_) => throw StateError('completed callback'),
      );

      expect(await controller.runAction('refresh'), isTrue);
      expect(executions, 1);
      expect(controller.isActionRunning('refresh'), isFalse);

      controller.dispose();
    });

    test('starts lifecycle only after confirmation succeeds', () async {
      final confirmation = Completer<bool>();
      final lifecycle = <String>[];
      final controller = AppToolboxController(
        registry: AppToolboxRegistry(
          actions: [
            AppToolboxAction(
              id: 'danger',
              title: 'Danger',
              requiresConfirmation: true,
              confirm: () => confirmation.future,
              execute: () async {},
            ),
          ],
        ),
        onActionStarted: lifecycle.add,
      );

      final execution = controller.runAction('danger');
      await Future<void>.delayed(Duration.zero);
      expect(lifecycle, isEmpty);

      confirmation.complete(true);
      expect(await execution, isTrue);
      expect(lifecycle, ['danger']);

      controller.dispose();
    });

    test('confirmation cancellation does not execute the action', () async {
      var executions = 0;
      var starts = 0;
      final controller = AppToolboxController(
        registry: AppToolboxRegistry(
          actions: [
            AppToolboxAction(
              id: 'danger',
              title: 'Danger',
              requiresConfirmation: true,
              confirm: () async => false,
              execute: () async => executions++,
            ),
          ],
        ),
        onActionStarted: (_) => starts++,
      );

      expect(await controller.runAction('danger'), isFalse);
      expect(executions, 0);
      expect(starts, 0);
      expect(controller.isActionRunning('danger'), isFalse);

      controller.dispose();
    });

    test('confirmation and execution errors report failure safely', () async {
      final failed = <String>[];
      final errors = <String>[];
      var executions = 0;
      final controller = AppToolboxController(
        registry: AppToolboxRegistry(
          actions: [
            AppToolboxAction(
              id: 'confirm-error',
              title: 'Confirm error',
              requiresConfirmation: true,
              confirm: () async => throw StateError('confirmation failed'),
              execute: () async => executions++,
            ),
            AppToolboxAction(
              id: 'execute-error',
              title: 'Execute error',
              execute: () async => throw StateError('execution failed'),
            ),
          ],
        ),
        onActionFailed: (id, _, _) => failed.add(id),
        onActionError: (id, _, _) => errors.add(id),
      );

      expect(await controller.runAction('confirm-error'), isFalse);
      expect(await controller.runAction('execute-error'), isFalse);
      await Future<void>.delayed(Duration.zero);
      expect(executions, 0);
      expect(failed, ['confirm-error', 'execute-error']);
      expect(errors, ['confirm-error', 'execute-error']);

      controller.dispose();
    });

    test('visibility and policy exceptions fail closed', () async {
      final controller = AppToolboxController(
        registry: AppToolboxRegistry(
          actions: [
            AppToolboxAction(id: 'visible', title: 'Visible', execute: () {}),
            AppToolboxAction(id: 'hidden', title: 'Hidden', execute: () {}),
            AppToolboxAction(
              id: 'disabled',
              title: 'Disabled',
              enabled: false,
              execute: () {},
            ),
          ],
        ),
        policy: AppToolboxPolicy(
          canOpen: () => throw StateError('policy error'),
          canSeeAction: (action) {
            if (action.id == 'hidden') {
              throw StateError('policy error');
            }
            return true;
          },
          canExecuteAction: (action) {
            if (action.id == 'visible') {
              throw StateError('policy error');
            }
            return true;
          },
        ),
      );

      controller.open();
      expect(controller.isOpen, isFalse);
      expect(controller.visibleActions.map((action) => action.id), ['visible']);
      expect(await controller.runAction('visible'), isFalse);
      expect(await controller.runAction('hidden'), isFalse);
      expect(await controller.runAction('disabled'), isFalse);

      controller.dispose();
    });

    test(
      'keeps an action locked until the timed out future completes',
      () async {
        final completion = Completer<void>();
        var executions = 0;
        var failures = 0;
        final controller = AppToolboxController(
          registry: AppToolboxRegistry(
            actions: [
              AppToolboxAction(
                id: 'slow',
                title: 'Slow',
                timeout: const Duration(milliseconds: 1),
                execute: () {
                  executions++;
                  return completion.future;
                },
              ),
            ],
          ),
          onActionFailed: (_, _, _) => failures++,
        );

        expect(await controller.runAction('slow'), isFalse);
        expect(executions, 1);
        expect(failures, 1);
        expect(controller.isActionRunning('slow'), isTrue);
        expect(await controller.runAction('slow'), isFalse);
        expect(executions, 1);

        completion.complete();
        await Future<void>.delayed(Duration.zero);
        expect(controller.isActionRunning('slow'), isFalse);

        controller.dispose();
      },
    );

    test(
      'late completion after timeout does not report a second callback',
      () async {
        final completion = Completer<void>();
        var completed = 0;
        var failed = 0;
        var errors = 0;
        final controller = AppToolboxController(
          registry: AppToolboxRegistry(
            actions: [
              AppToolboxAction(
                id: 'slow',
                title: 'Slow',
                timeout: const Duration(milliseconds: 1),
                execute: () => completion.future,
              ),
            ],
          ),
          onActionCompleted: (_) => completed++,
          onActionFailed: (_, _, _) => failed++,
          onActionError: (_, _, _) => errors++,
        );

        expect(await controller.runAction('slow'), isFalse);
        completion.complete();
        await Future<void>.delayed(Duration.zero);
        expect(completed, 0);
        expect(failed, 1);
        expect(errors, 1);

        controller.dispose();
      },
    );

    test('does not report callbacks after dispose during execution', () async {
      final completion = Completer<void>();
      var started = 0;
      var completed = 0;
      final controller = AppToolboxController(
        registry: AppToolboxRegistry(
          actions: [
            AppToolboxAction(
              id: 'load',
              title: 'Load',
              execute: () => completion.future,
            ),
          ],
        ),
        onActionStarted: (_) => started++,
        onActionCompleted: (_) => completed++,
      );

      final execution = controller.runAction('load');
      await Future<void>.delayed(Duration.zero);
      expect(started, 1);

      controller.dispose();
      completion.complete();

      expect(await execution, isTrue);
      await Future<void>.delayed(Duration.zero);
      expect(completed, 0);
    });

    test('rejects duplicate registry ids', () {
      expect(
        () => AppToolboxController(
          registry: AppToolboxRegistry(
            actions: [
              AppToolboxAction(id: 'same', title: 'First', execute: () {}),
              AppToolboxAction(id: 'same', title: 'Second', execute: () {}),
            ],
          ),
        ),
        throwsArgumentError,
      );

      expect(
        () => AppToolboxController(
          registry: AppToolboxRegistry(
            snapshots: [
              AppToolboxSnapshot(id: ' ', title: 'Empty', read: () => null),
            ],
          ),
        ),
        throwsArgumentError,
      );
    });
  });
}
