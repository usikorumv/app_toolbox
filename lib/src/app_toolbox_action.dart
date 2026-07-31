import 'dart:async';

class AppToolboxAction {
  const AppToolboxAction({
    required this.id,
    required this.title,
    required this.execute,
    this.description,
  });

  final String id;
  final String title;
  final String? description;
  final FutureOr<void> Function() execute;
}
