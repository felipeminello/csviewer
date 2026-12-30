import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  /// The first window comes from MainMenu.xib; the others from `create`.
  override func awakeFromNib() {
    installFlutter()

    // A data grid needs room: open large and centred.
    let screen = self.screen ?? NSScreen.main
    let visible = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1280, height: 800)
    self.setFrame(Self.defaultFrame(in: visible), display: true)

    super.awakeFromNib()
  }

  /// A new window, slightly offset from `other` so that both stay visible.
  static func create(cascadingFrom other: NSWindow?) -> MainFlutterWindow {
    let screen = other?.screen ?? NSScreen.main
    let visible = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1280, height: 800)
    let window = MainFlutterWindow(
      contentRect: defaultFrame(in: visible),
      styleMask: [.titled, .closable, .miniaturizable, .resizable],
      backing: .buffered,
      defer: false
    )
    // ARC owns the window; the AppKit default would release it once more.
    window.isReleasedWhenClosed = false
    window.title = DocumentWindowController.appName
    window.installFlutter()

    window.setFrame(defaultFrame(in: visible), display: true)
    if let other = other, !other.isMiniaturized, !other.styleMask.contains(.fullScreen) {
      // From .zero, AppKit leaves `other` in place and returns the next point.
      window.setFrameTopLeftPoint(other.cascadeTopLeft(from: .zero))
    }
    return window
  }

  private static func defaultFrame(in visible: NSRect) -> NSRect {
    let width = min(1360, visible.width - 80)
    let height = min(860, visible.height - 80)
    return NSRect(
      x: visible.midX - width / 2,
      y: visible.midY - height / 2,
      width: width,
      height: height
    )
  }

  private func installFlutter() {
    let flutterViewController = FlutterViewController()
    self.contentViewController = flutterViewController
    // Refuse to be squeezed to a size where the toolbar no longer fits.
    self.minSize = NSSize(width: 720, height: 420)

    RegisterGeneratedPlugins(registry: flutterViewController)
    DocumentWindows.shared.register(
      self, messenger: flutterViewController.engine.binaryMessenger)
  }
}
