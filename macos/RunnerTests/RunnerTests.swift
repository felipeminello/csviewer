import Cocoa
import FlutterMacOS
import XCTest

@testable import CSViewer

/// Runs inside the real app, with one Flutter engine per window.
class RunnerTests: XCTestCase {
  private var folder: URL!

  override func setUpWithError() throws {
    continueAfterFailure = false
    folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
  }

  override func tearDownWithError() throws {
    try FileManager.default.removeItem(at: folder)
  }

  func testEachFileGetsItsOwnWindow() throws {
    let first = try csv("primeiro.csv")
    let second = try csv("segundo.csv")
    // Above 128 MiB, so it is read from disk on demand.
    let large = try csv("grande.csv", minimumSize: 140_000_000)

    // The empty window from launch takes the first file; the rest get new ones.
    DocumentWindows.shared.open(first)
    waitFor("first file") { self.titles == ["primeiro.csv"] }
    DocumentWindows.shared.open(second)
    waitFor("second window") { self.titles == ["primeiro.csv", "segundo.csv"] }
    XCTAssertNotEqual(
      window("primeiro.csv")?.frame.origin, window("segundo.csv")?.frame.origin)

    // Closing a window stops its engine and releases its file.
    DocumentWindows.shared.open(large)
    waitFor("large file open") { self.window("grande.csv") != nil && self.isOpen(large) }
    weak var engine: FlutterEngine?
    // The pool keeps this test from holding on to the engine by itself.
    autoreleasepool {
      let window = self.window("grande.csv")
      engine = (window?.contentViewController as? FlutterViewController)?.engine
      XCTAssertNotNil(engine)
      window?.close()
    }
    waitFor("large file released") { !self.isOpen(large) }
    waitFor("engine shut down") { engine == nil }
    XCTAssertEqual(titles, ["primeiro.csv", "segundo.csv"])

    // The menu bar follows the main window and acts only on its file.
    let firstWindow = try XCTUnwrap(window("primeiro.csv"))
    firstWindow.becomeMain()
    // Both files enable the command, so the switch itself cannot be observed.
    RunLoop.main.run(until: Date(timeIntervalSinceNow: 1))
    waitFor("menu of the first window") { self.closeFileItem?.isEnabled == true }
    let item = try XCTUnwrap(closeFileItem)
    NSApp.sendAction(try XCTUnwrap(item.action), to: item.target, from: item)
    waitFor("first window empty") { self.window("primeiro.csv") == nil }
    XCTAssertNotNil(window("segundo.csv"))
    waitFor("command disabled") { self.closeFileItem?.isEnabled == false }

    window("segundo.csv")?.becomeMain()
    waitFor("menu of the second window") { self.closeFileItem?.isEnabled == true }

    // The window left empty is reused.
    DocumentWindows.shared.open(first)
    waitFor("empty window reused") { firstWindow.title == "primeiro.csv" }
    XCTAssertEqual(titles, ["primeiro.csv", "segundo.csv"])
  }

  // MARK: - Helpers

  private var windows: [NSWindow] {
    NSApp.windows.filter { $0 is MainFlutterWindow && $0.isVisible }
  }

  private var titles: [String] { windows.map(\.title).sorted() }

  private func window(_ title: String) -> NSWindow? { windows.first { $0.title == title } }

  private var closeFileItem: NSMenuItem? {
    NSApp.mainMenu?.item(withTitle: "Arquivo")?.submenu?.item(withTitle: "Fechar arquivo")
  }

  private func csv(_ name: String, minimumSize: Int = 0) throws -> String {
    let url = folder.appendingPathComponent(name)
    var data = Data("nome,valor\n".utf8)
    let block = Data(String(repeating: "ana,1\n", count: 100_000).utf8)
    repeat { data.append(block) } while data.count < minimumSize
    try data.write(to: url)
    return url.path
  }

  /// Whether this process holds a file descriptor for `path`.
  private func isOpen(_ path: String) -> Bool {
    let suffix = path.components(separatedBy: "/").suffix(2).joined(separator: "/")
    var buffer = [CChar](repeating: 0, count: Int(PATH_MAX))
    return (0..<getdtablesize()).contains { descriptor in
      fcntl(descriptor, F_GETPATH, &buffer) == 0 && String(cString: buffer).hasSuffix(suffix)
    }
  }

  private func waitFor(_ what: String, _ condition: @escaping () -> Bool) {
    let deadline = Date(timeIntervalSinceNow: 15)
    while !autoreleasepool(invoking: condition) {
      if Date() > deadline { return XCTFail("timeout: \(what); windows: \(titles)") }
      RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.05))
    }
  }
}
