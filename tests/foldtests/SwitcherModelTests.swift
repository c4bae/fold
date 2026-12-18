import XCTest
@testable import Fold

@MainActor
final class SwitcherModelTests: XCTestCase {
    private func makeModel(windowCount: Int, highlighted: CGWindowID) -> (model: SwitcherModel, session: Int) {
        let model = SwitcherModel()
        let session = model.beginSession()
        let windows = (1...windowCount).map { index in
            WindowInfo(
                id: CGWindowID(index), pid: 1, appName: "App", title: "Window \(index)",
                frame: CGRect(x: 0, y: 0, width: 800, height: 600), icon: nil
            )
        }
        model.setWindows(windows, session: session)
        model.highlightedID = highlighted
        return (model, session)
    }

    func testRemovingHighlightedRowHighlightsTheOneThatTakesItsPlace() {
        let (model, session) = makeModel(windowCount: 3, highlighted: 2)
        model.removeWindow(2, session: session)
        XCTAssertEqual(model.windows.map(\.id), [1, 3])
        XCTAssertEqual(model.highlightedID, 3)
    }

    func testRemovingHighlightedLastRowHighlightsTheNewLastRow() {
        let (model, session) = makeModel(windowCount: 3, highlighted: 3)
        model.removeWindow(3, session: session)
        XCTAssertEqual(model.highlightedID, 2)
    }

    func testRemovingAnotherRowKeepsTheHighlight() {
        let (model, session) = makeModel(windowCount: 3, highlighted: 3)
        model.removeWindow(1, session: session)
        XCTAssertEqual(model.windows.map(\.id), [2, 3])
        XCTAssertEqual(model.highlightedID, 3)
    }

    func testRemovingTheOnlyRowLeavesAnEmptyList() {
        let (model, session) = makeModel(windowCount: 1, highlighted: 1)
        model.removeWindow(1, session: session)
        XCTAssertTrue(model.windows.isEmpty)
        XCTAssertNil(model.highlightedID)
    }

    func testIgnoresRemovalFromAnEarlierSession() {
        let (model, session) = makeModel(windowCount: 2, highlighted: 1)
        let windows = model.windows
        let newSession = model.beginSession()
        model.setWindows(windows, session: newSession)
        model.removeWindow(1, session: session)
        XCTAssertEqual(model.windows.map(\.id), [1, 2])
    }

    func testAWindowCanOnlyStartClosingOnce() {
        let (model, session) = makeModel(windowCount: 2, highlighted: 1)
        XCTAssertTrue(model.beginClosing(1))
        XCTAssertFalse(model.beginClosing(1))
        model.endClosing(1, session: session)
        XCTAssertTrue(model.beginClosing(1))
    }
}
