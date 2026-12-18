import AppKit
import SwiftUI
import XCTest
@testable import Fold

@MainActor
final class StripViewTests: XCTestCase {
    private let size = CGSize(width: 500, height: 80)

    /// Clicks a row at `x` and returns what the click triggered.
    private func click(atX x: CGFloat) -> [String] {
        var events: [String] = []
        let info = WindowInfo(
            id: 1, pid: 1, appName: "App", title: String(repeating: "Long title ", count: 20),
            frame: CGRect(x: 0, y: 0, width: 800, height: 600), icon: nil
        )
        let view = StripView(
            window: info, isHighlighted: true, isClosing: false, height: size.height,
            onClose: { events.append("close") }
        )
        .onTapGesture { events.append("select") }

        let window = NSWindow(contentRect: CGRect(origin: .zero, size: size), styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = FirstMouseHostingView(rootView: view)
        window.orderFrontRegardless()
        defer { window.close() }
        RunLoop.main.run(until: Date().addingTimeInterval(0.1))

        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            let event = NSEvent.mouseEvent(
                with: type, location: CGPoint(x: x, y: size.height / 2), modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                context: nil, eventNumber: 0, clickCount: 1, pressure: 1
            )!
            window.sendEvent(event)
            RunLoop.main.run(until: Date().addingTimeInterval(0.1))
        }
        return events
    }

    func testClickingTheCloseButtonOnlyCloses() {
        XCTAssertEqual(click(atX: size.width - 28), ["close"])
    }

    func testClickingElsewhereOnTheRowOnlySelects() {
        XCTAssertEqual(click(atX: 200), ["select"])
    }
}
