import XCTest
@testable import Fold

final class WindowFilterTests: XCTestCase {
    private func window(
        _ id: CGWindowID,
        layer: Int = 0,
        size: CGSize = CGSize(width: 800, height: 600),
        app: String = "App",
        bundleID: String? = "com.example.app",
        pid: pid_t = 1,
        title: String = "Document",
        origin: CGPoint = .zero
    ) -> WindowCandidate {
        WindowCandidate(
            id: id, layer: layer, frame: CGRect(origin: origin, size: size), appName: app, bundleID: bundleID,
            pid: pid, title: title
        )
    }

    func testDropsNonNormalLayersSmallWindowsAndUnnamedApps() {
        let result = WindowFilter.switchable(
            [
                window(1),
                window(2, layer: 25),
                window(3, size: CGSize(width: 100, height: 600)),
                window(4, size: CGSize(width: 800, height: 50)),
                window(5, app: ""),
            ],
            zOrder: [],
            ownBundleID: nil
        )
        XCTAssertEqual(result.map(\.id), [1])
    }

    func testExcludesOwnWindows() {
        let result = WindowFilter.switchable(
            [window(1, bundleID: "com.c4bae.Fold"), window(2)],
            zOrder: [],
            ownBundleID: "com.c4bae.Fold"
        )
        XCTAssertEqual(result.map(\.id), [2])
    }

    func testOrdersFrontToBackWithUnknownWindowsLast() {
        let result = WindowFilter.switchable(
            [window(1), window(2), window(3), window(4)],
            zOrder: [3, 99, 1],
            ownBundleID: nil
        )
        XCTAssertEqual(result.map(\.id), [3, 1, 2, 4])
    }

    /// Chrome's full-screen toolbar is its own untitled window over the top of
    /// the real one.
    func testDropsUntitledWindowsInsideALargerWindowOfTheSameApp() {
        let full = CGSize(width: 1470, height: 923)
        let strip = CGSize(width: 1470, height: 115)
        let result = WindowFilter.switchable(
            [
                window(1, size: full, title: "Page"),
                window(2, size: strip, title: ""),
                window(3, size: strip, title: "Titled overlay"),
                window(4, size: strip, pid: 2, title: ""),
                window(5, size: strip, title: "", origin: CGPoint(x: 0, y: 900)),
            ],
            zOrder: [],
            ownBundleID: nil
        )
        XCTAssertEqual(result.map(\.id), [1, 3, 4, 5])
    }
}

final class HighlightNavigationTests: XCTestCase {
    func testWrapsBothWays() {
        XCTAssertEqual(HighlightNavigation.index(from: 2, by: 1, count: 3), 0)
        XCTAssertEqual(HighlightNavigation.index(from: 0, by: -1, count: 3), 2)
        XCTAssertEqual(HighlightNavigation.index(from: 1, by: 1, count: 3), 2)
    }

    func testStartsFromEdgeWithoutCurrent() {
        XCTAssertEqual(HighlightNavigation.index(from: nil, by: 1, count: 3), 0)
        XCTAssertEqual(HighlightNavigation.index(from: nil, by: -1, count: 3), 2)
    }

    func testEmptyListHasNoHighlight() {
        XCTAssertNil(HighlightNavigation.index(from: nil, by: 1, count: 0))
    }
}
