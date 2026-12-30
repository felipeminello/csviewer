import Cocoa
import FlutterMacOS

/// The native side of one document window. Every window runs its own Flutter
/// engine, so each has its own channel, its own file and its own state.
final class DocumentWindowController {
  static let channelName = "csviewer/window"

  let window: MainFlutterWindow
  private let channel: FlutterMethodChannel

  /// Files can arrive before Dart is listening; it collects them with "ready".
  private var pendingFile: String?
  private var isReady = false
  private var hasDocument = false

  /// Whether a file can be opened here without replacing another one.
  var isBlank: Bool { !hasDocument && pendingFile == nil }

  init(window: MainFlutterWindow, messenger: FlutterBinaryMessenger) {
    self.window = window
    channel = FlutterMethodChannel(name: Self.channelName, binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else {
        result(nil)
        return
      }
      self.handle(call, result: result)
    }
  }

  private func handle(_ call: FlutterMethodCall, result: FlutterResult) {
    switch call.method {
    case "ready":
      isReady = true
      var reply: [String: Any] = ["active": DocumentWindows.shared.isActive(self)]
      reply["file"] = pendingFile
      // From here on Dart reports whether the window has a document.
      hasDocument = pendingFile != nil
      pendingFile = nil
      result(reply)
    case "documentChanged":
      let path = call.arguments as? String
      hasDocument = path != nil
      window.title = path.map { ($0 as NSString).lastPathComponent } ?? Self.appName
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  func open(_ path: String) {
    if isReady {
      hasDocument = true
      channel.invokeMethod("openFile", arguments: path)
    } else {
      pendingFile = path
    }
  }

  func setActive(_ active: Bool) {
    // Before "ready" there is nobody listening; its reply carries the state.
    if isReady { channel.invokeMethod("setActive", arguments: active) }
  }

  /// Lets Dart release the file and stop its background isolate, and only then
  /// shuts the engine down. Detaching the view controller is what does it:
  /// an engine that is merely released is never freed.
  func tearDown() {
    channel.invokeMethod("windowClosed", arguments: nil) { _ in
      DispatchQueue.main.async {
        self.channel.setMethodCallHandler(nil)
        let flutter = self.window.contentViewController as? FlutterViewController
        flutter?.engine.viewController = nil
        self.window.contentViewController = nil
      }
    }
  }

  static var appName: String {
    Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String ?? "CSViewer"
  }
}

/// All open windows, and the rule for where a file from Finder goes: an empty
/// window if there is one, otherwise a new window.
final class DocumentWindows {
  static let shared = DocumentWindows()

  private var controllers: [DocumentWindowController] = []
  private(set) weak var active: DocumentWindowController?

  private init() {
    let center = NotificationCenter.default
    center.addObserver(
      self, selector: #selector(windowDidBecomeMain(_:)),
      name: NSWindow.didBecomeMainNotification, object: nil)
    center.addObserver(
      self, selector: #selector(windowWillClose(_:)),
      name: NSWindow.willCloseNotification, object: nil)
  }

  func register(_ window: MainFlutterWindow, messenger: FlutterBinaryMessenger) {
    let controller = DocumentWindowController(window: window, messenger: messenger)
    controllers.append(controller)
    activate(controller)
  }

  func isActive(_ controller: DocumentWindowController) -> Bool {
    controller === active
  }

  func open(_ path: String) {
    if let blank = controllers.first(where: { $0.isBlank }) {
      blank.open(path)
      blank.window.makeKeyAndOrderFront(nil)
      return
    }
    let window = MainFlutterWindow.create(cascadingFrom: active?.window)
    // Creating the window registered its controller.
    controllers.first { $0.window === window }?.open(path)
    window.makeKeyAndOrderFront(nil)
  }

  /// The menu bar is shared by the whole app, so exactly one window (the main
  /// one) may drive it.
  private func activate(_ controller: DocumentWindowController) {
    guard controller !== active else { return }
    active?.setActive(false)
    active = controller
    controller.setActive(true)
  }

  @objc private func windowDidBecomeMain(_ notification: Notification) {
    guard let controller = controller(for: notification) else { return }
    activate(controller)
  }

  @objc private func windowWillClose(_ notification: Notification) {
    guard let controller = controller(for: notification) else { return }
    controllers.removeAll { $0 === controller }
    controller.setActive(false)
    if active === controller { active = nil }
    controller.tearDown()
  }

  private func controller(for notification: Notification) -> DocumentWindowController? {
    controllers.first { $0.window === notification.object as? NSWindow }
  }
}

@main
class AppDelegate: FlutterAppDelegate {
  override func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
    return true
  }

  override func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
    return true
  }

  /// Files opened through Finder ("Abrir com", double click, drop on the Dock
  /// icon). Each one gets a window of its own.
  override func application(_ application: NSApplication, open urls: [URL]) {
    for url in urls where url.isFileURL {
      DocumentWindows.shared.open(url.path)
    }
  }
}
