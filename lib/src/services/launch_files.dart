import 'dart:io';

/// The files among the command line [args]. Windows starts the app with the
/// path of the file that was double clicked.
List<String> launchFiles(List<String> args) =>
    args.where((arg) => arg.isNotEmpty && !arg.startsWith('-')).toList();

/// Opens each file in a window of its own by starting the app again: outside
/// macOS every window is a separate process.
Future<void> openInNewWindows(Iterable<String> files) async {
  for (final file in files) {
    await Process.start(
      Platform.resolvedExecutable,
      <String>[file],
      mode: ProcessStartMode.detached,
    );
  }
}
