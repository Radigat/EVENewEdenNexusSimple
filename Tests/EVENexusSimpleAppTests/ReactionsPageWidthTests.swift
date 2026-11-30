import AppKit
@testable import EVENexusCore
import SwiftData
import SwiftUI
import Testing

@testable import EVENexusSimpleApp

/// The reaction page keeps its 1,500 pt content column, but its scroll view
/// must fill the detail column. Otherwise the scroll view shrinks to the
/// column, the grid canvas ends with it and wide windows show grey bands on
/// both sides (owner report 29.11.2026).
@MainActor
struct ReactionsPageWidthTests {
  @Test
  func reactionScrollViewFillsTheDetailColumn() throws {
    let schema = Schema(versionedSchema: EVENexusSchemaV3.self)
    let container = try ModelContainer(
      for: schema,
      configurations: [ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)]
    )
    let column = NSView()
    let page = NSView()
    let controller = NSHostingController(
      rootView: NavigationSplitView {
        Text("Navigation").navigationSplitViewColumnWidth(220)
      } detail: {
        ZStack {
          Color.clear.background(ReactionsWidthFrameProbe(view: column))
          ReactionsView().background(ReactionsWidthFrameProbe(view: page))
        }
      }
      .environment(RuntimeState(startBackgroundServices: false))
      .modelContainer(container)
      .environment(\.locale, Locale(identifier: "de"))
    )
    let window = NSWindow(
      contentRect: NSRect(x: 0, y: 0, width: 1_280, height: 760),
      styleMask: [.titled, .resizable, .fullSizeContentView],
      backing: .buffered,
      defer: false
    )
    window.isReleasedWhenClosed = false
    window.contentViewController = controller
    defer { window.close() }

    for size in [NSSize(width: 3_000, height: 1_300), NSSize(width: 900, height: 540)] {
      window.setContentSize(size)
      controller.view.layoutSubtreeIfNeeded()
      RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.02))
      controller.view.layoutSubtreeIfNeeded()

      let columnFrame = column.convert(column.bounds, to: nil)
      let pageFrame = page.convert(page.bounds, to: nil)
      #expect(page.window === window)
      #expect(columnFrame.width > 600)
      #expect(abs(pageFrame.minX - columnFrame.minX) <= 1)
      #expect(abs(pageFrame.maxX - columnFrame.maxX) <= 1)
    }
  }
}

private struct ReactionsWidthFrameProbe: NSViewRepresentable {
  let view: NSView
  func makeNSView(context: Context) -> NSView { view }
  func updateNSView(_ nsView: NSView, context: Context) {}
}
