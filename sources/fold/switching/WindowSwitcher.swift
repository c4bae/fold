import AppKit
import ApplicationServices

/// Brings a window to the front.
@MainActor
protocol WindowSwitcher {
    func switchTo(_ window: WindowInfo)
}

/// Activates the window's app. The app decides which of its windows comes
/// forward, so on its own this can't pick between two windows of one app.
struct AppActivationSwitcher: WindowSwitcher {
    func switchTo(_ window: WindowInfo) {
        guard let app = NSRunningApplication(processIdentifier: window.pid) else { return }
        // Since macOS 14 activation is cooperative: the active app must yield
        // before another app may activate.
        NSApp.yieldActivation(to: app)
        app.activate()
    }
}

/// Raises the exact window through the Accessibility API, then activates its
/// app. Without Accessibility permission this only activates the app.
struct AccessibilityWindowSwitcher: WindowSwitcher {
    private let activation = AppActivationSwitcher()

    func switchTo(_ window: WindowInfo) {
        if PermissionManager.hasAccessibility, let element = AccessibilityWindow.element(for: window) {
            // Main makes it the app's front window, so activation keeps it
            // there; raise reorders it above the app's other windows.
            AXUIElementSetAttributeValue(element, kAXMainAttribute as CFString, kCFBooleanTrue)
            AXUIElementPerformAction(element, kAXRaiseAction as CFString)
        }
        activation.switchTo(window)
    }
}
