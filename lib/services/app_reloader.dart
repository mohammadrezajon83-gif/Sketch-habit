/// Lets a screen ask the whole app to read its data again (after a restore).
class AppReloader {
  const AppReloader(this.reload);

  final Future<void> Function() reload;
}
