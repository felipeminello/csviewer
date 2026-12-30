import 'package:flutter/widgets.dart';

/// Sends the menus to macOS only while this window is the main one.
///
/// The menu bar belongs to the whole app, but each window has its own engine:
/// without this, a window finishing a load in the background would take over
/// the menu bar, and its commands would act on the wrong file.
class WindowMenuDelegate extends DefaultPlatformMenuDelegate {
  WindowMenuDelegate({super.channel});

  bool _active = false;
  List<PlatformMenuItem>? _menus;

  set active(bool value) {
    if (value == _active) return;
    _active = value;
    final menus = _menus;
    if (value && menus != null) super.setMenus(menus);
  }

  @override
  void setMenus(List<PlatformMenuItem> topLevelMenus) {
    _menus = topLevelMenus;
    if (_active) super.setMenus(topLevelMenus);
  }
}
