import ApplicationServices

enum WindowCloseResult {
    case closed
    /// Still on screen after the press, most likely asking to save changes.
    case stillOpen
    /// The window wasn't found or has no usable close button.
    case unavailable
}

/// Closes a window the way its own close button would.
@MainActor
protocol WindowCloser {
    func close(_ window: WindowInfo) async -> WindowCloseResult
}

/// Presses the window's close button through the Accessibility API, then waits
/// for the window to go away. Never forces a window closed.
struct AccessibilityWindowCloser: WindowCloser {
    private static let timeout: Duration = .seconds(1)
    private static let pollInterval: Duration = .milliseconds(50)

    func close(_ window: WindowInfo) async -> WindowCloseResult {
        guard let element = AccessibilityWindow.element(for: window),
              let button = Self.closeButton(of: element) else { return .unavailable }

        // An app that answers the press with a modal dialog doesn't reply in
        // time, so a timeout still counts as pressed.
        let error = AXUIElementPerformAction(button, kAXPressAction as CFString)
        guard error == .success || error == .cannotComplete else { return .unavailable }

        let deadline = ContinuousClock.now + Self.timeout
        while ContinuousClock.now < deadline {
            if !Self.isOnScreen(window.id) { return .closed }
            try? await Task.sleep(for: Self.pollInterval)
        }
        return Self.isOnScreen(window.id) ? .stillOpen : .closed
    }

    private static func closeButton(of window: AXUIElement) -> AXUIElement? {
        // Timeouts are per element, so the app's doesn't carry over.
        AXUIElementSetMessagingTimeout(window, AccessibilityWindow.messagingTimeout)
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(window, kAXCloseButtonAttribute as CFString, &value) == .success,
              let value, CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        let button = value as! AXUIElement
        AXUIElementSetMessagingTimeout(button, AccessibilityWindow.messagingTimeout)

        var enabled: CFTypeRef?
        AXUIElementCopyAttributeValue(button, kAXEnabledAttribute as CFString, &enabled)
        return (enabled as? Bool) == false ? nil : button
    }

    private static func isOnScreen(_ id: CGWindowID) -> Bool {
        let info = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
        return info.contains { $0[kCGWindowNumber as String] as? CGWindowID == id }
    }
}
