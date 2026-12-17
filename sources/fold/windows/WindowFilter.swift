import CoreGraphics

/// The fields of a window needed to decide whether it is switchable.
struct WindowCandidate: Equatable {
    let id: CGWindowID
    let layer: Int
    let frame: CGRect
    let appName: String
    let bundleID: String?
    let pid: pid_t
    let title: String
}

enum WindowFilter {
    static let minimumSize: CGFloat = 100

    /// Keeps normal app windows (layer 0, larger than the minimum size, owned
    /// by a named app other than `ownBundleID`), ordered front to back by
    /// `zOrder`. Windows missing from `zOrder` go last, in their input order.
    /// Untitled windows lying inside a larger window of the same app are
    /// overlays, not windows (e.g. Chrome's full-screen toolbar), and are
    /// dropped.
    static func switchable(
        _ candidates: [WindowCandidate],
        zOrder: [CGWindowID],
        ownBundleID: String?
    ) -> [WindowCandidate] {
        let rank = Dictionary(zOrder.enumerated().map { ($1, $0) }, uniquingKeysWith: { first, _ in first })
        let normal = candidates.filter { window in
            window.layer == 0
                && window.frame.width > minimumSize
                && window.frame.height > minimumSize
                && !window.appName.isEmpty
                && (ownBundleID == nil || window.bundleID != ownBundleID)
        }
        return normal
            .filter { !isOverlay($0, among: normal) }
            .enumerated()
            .sorted { lhs, rhs in
                let l = rank[lhs.element.id] ?? Int.max
                let r = rank[rhs.element.id] ?? Int.max
                return l != r ? l < r : lhs.offset < rhs.offset
            }
            .map(\.element)
    }

    private static func isOverlay(_ window: WindowCandidate, among windows: [WindowCandidate]) -> Bool {
        guard window.title.isEmpty else { return false }
        let area = window.frame.width * window.frame.height
        // Inset by a point to tolerate frames that differ by rounding.
        let bounds = window.frame.insetBy(dx: 1, dy: 1)
        return windows.contains { other in
            other.id != window.id
                && other.pid == window.pid
                && other.frame.width * other.frame.height > area
                && other.frame.contains(bounds)
        }
    }
}
