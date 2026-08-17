/// A read-only value exposed by the host toolbox page.
class AppToolboxSnapshot {
  /// Creates a snapshot definition.
  const AppToolboxSnapshot({
    required this.id,
    required this.title,
    required this.read,
    this.description,
  });

  /// Stable identifier for this snapshot.
  final String id;

  /// Human-readable snapshot title.
  final String title;

  /// Optional supporting text displayed by the host page.
  final String? description;

  /// Reads the current value synchronously.
  final Object? Function() read;
}
