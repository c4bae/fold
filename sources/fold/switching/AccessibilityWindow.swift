import ApplicationServices

/// Finds the Accessibility element behind a listed window.
enum AccessibilityWindow {
    /// Keeps an unresponsive app from stalling the main thread for the default
    /// six seconds.
    static let messagingTimeout: Float = 0.5

    static func element(for window: WindowInfo) -> AXUIElement? {
        let app = AXUIElementCreateApplication(window.pid)
        AXUIElementSetMessagingTimeout(app, messagingTimeout)
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(app, kAXWindowsAttribute as CFString, &value) == .success,
              let elements = value as? [AXUIElement] else { return nil }

        let candidates = elements.map { element in
            WindowMatcher.Candidate(
                windowID: windowID(of: element),
                title: string(element, kAXTitleAttribute) ?? "",
                frame: frame(of: element) ?? .null
            )
        }
        let target = WindowMatcher.Target(id: window.id, title: window.title, frame: window.frame)
        return WindowMatcher.index(of: target, in: candidates).map { elements[$0] }
    }

    private static func windowID(of element: AXUIElement) -> CGWindowID? {
        var id: CGWindowID = 0
        return _AXUIElementGetWindow(element, &id) == .success ? id : nil
    }

    private static func string(_ element: AXUIElement, _ attribute: String) -> String? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success else { return nil }
        return value as? String
    }

    /// Top-left-origin global coordinates, the same space as window-server frames.
    private static func frame(of element: AXUIElement) -> CGRect? {
        var position = CGPoint.zero
        var size = CGSize.zero
        guard let positionValue = axValue(element, kAXPositionAttribute),
              let sizeValue = axValue(element, kAXSizeAttribute),
              AXValueGetValue(positionValue, .cgPoint, &position),
              AXValueGetValue(sizeValue, .cgSize, &size) else { return nil }
        return CGRect(origin: position, size: size)
    }

    private static func axValue(_ element: AXUIElement, _ attribute: String) -> AXValue? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success,
              let value, CFGetTypeID(value) == AXValueGetTypeID() else { return nil }
        return (value as! AXValue)
    }
}

/// Private but long-stable HIServices call (used by most window switchers):
/// the window-server ID behind an Accessibility window. The public API has no
/// equivalent, and matching by title and frame alone is ambiguous.
@_silgen_name("_AXUIElementGetWindow")
private func _AXUIElementGetWindow(_ element: AXUIElement, _ id: UnsafeMutablePointer<CGWindowID>) -> AXError
