import 'dart:io' show Platform;

import 'package:flutter/services.dart';

/// Talks to the native window this engine is running in. On macOS every
/// document window has its own engine, so there is one channel per window.
class WindowChannel {
  static const MethodChannel _channel = MethodChannel('csviewer/window');
  static String? _reportedPath;

  /// [onOpen] receives files from Finder (double click, "Abrir com", drop on
  /// the Dock icon), [onActive] whether this is the app's main window, and
  /// [onClosed] runs when the window closes: the engine is only shut down once
  /// it completes.
  static void listen({
    required void Function(String path) onOpen,
    required void Function(bool active) onActive,
    required Future<void> Function() onClosed,
  }) {
    if (!Platform.isMacOS) return;
    _channel.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'openFile':
          onOpen(call.arguments as String);
        case 'setActive':
          onActive(call.arguments as bool);
        case 'windowClosed':
          await onClosed();
      }
      return null;
    });
  }

  /// Announces that [listen] is in place. Returns the file this window was
  /// created for, if any, and whether it is the main window.
  static Future<({String? file, bool active})> ready() async {
    const fallback = (file: null, active: true);
    if (!Platform.isMacOS) return fallback;
    try {
      final reply = await _channel.invokeMapMethod<String, Object?>('ready');
      if (reply == null) return fallback;
      return (file: reply['file'] as String?, active: reply['active'] as bool? ?? true);
    } on PlatformException {
      return fallback;
    } on MissingPluginException {
      return fallback;
    }
  }

  /// Tells the window which file it shows (null for none).
  static Future<void> reportDocument(String? path) async {
    if (!(Platform.isMacOS || Platform.isWindows) || path == _reportedPath) return;
    _reportedPath = path;
    try {
      await _channel.invokeMethod<void>('documentChanged', path);
    } on MissingPluginException {
      // Not running inside the app's window (tests).
    }
  }
}
