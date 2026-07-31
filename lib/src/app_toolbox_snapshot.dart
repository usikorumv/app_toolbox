class AppToolboxSnapshot {
  const AppToolboxSnapshot({
    required this.id,
    required this.title,
    required this.read,
    this.description,
  });

  final String id;
  final String title;
  final String? description;
  final Object? Function() read;
}
