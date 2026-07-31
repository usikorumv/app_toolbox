import 'dart:async';

class AppToolboxAction {
  const AppToolboxAction({
    required this.id,
    required this.title,
    required this.execute,
    this.description,
    this.enabled = true,
    this.requiresConfirmation = false,
    this.confirm,
    this.timeout,
  });

  final String id;
  final String title;
  final String? description;
  final bool enabled;
  final bool requiresConfirmation;
  final FutureOr<bool> Function()? confirm;
  final Duration? timeout;
  final FutureOr<void> Function() execute;
}
