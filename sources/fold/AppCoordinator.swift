import AppKit

/// Owns the notch trigger, the overlay, and the switcher model, and wires
/// them together.
@MainActor
final class AppCoordinator {
    private let trigger = NotchTrigger()
    private let overlay = OverlayController()
    private let model = SwitcherModel()
    private let switcher: WindowSwitcher = AccessibilityWindowSwitcher()
    private let closer: WindowCloser = AccessibilityWindowCloser()
    private let thumbnailService = ThumbnailService()

    private static let authorURL = URL(string: "https://github.com/c4bae")!

    func start() {
        trigger.onTrigger = { [weak self] in self?.openSwitcher() }
        overlay.onDismiss = { [weak self] in
            self?.trigger.requireExit()
            self?.trigger.isEnabled = true
        }
        overlay.onKey = { [weak self] key in self?.handle(key) }
        overlay.setContent(
            OverlayRootView(
                model: model,
                onSelect: { [weak self] window in self?.select(window) },
                onClose: { [weak self] window in self?.close(window) },
                onBackgroundClick: { [weak self] in self?.overlay.hide() },
                onCreditClick: { [weak self] in
                    self?.overlay.hide()
                    NSWorkspace.shared.open(Self.authorURL)
                },
                onOpenPermissionSettings: { [weak self] in
                    // Close first; the overlay would cover System Settings.
                    self?.overlay.hide()
                    PermissionManager.requestScreenRecording()
                },
                onContentFrameChange: { [weak self] frame in
                    guard let self else { return }
                    self.overlay.setContentRect(self.overlay.screenRect(fromSwiftUIGlobal: frame))
                }
            )
        )
        trigger.start()
    }

    func openSwitcher() {
        guard !overlay.isVisible, let screen = NSScreen.switcherScreen else { return }
        trigger.isEnabled = false
        let session = model.beginSession()
        overlay.show(on: screen)

        guard PermissionManager.hasScreenRecording else {
            model.showPermissionNeeded()
            return
        }
        Task {
            do {
                let snapshot = try await WindowProvider.fetchWindows()
                let ids = snapshot.windows.map(\.id)
                model.setThumbnails(thumbnailService.cachedThumbnails(for: ids), session: session)
                model.setWindows(snapshot.windows, session: session)
                await thumbnailService.capture(snapshot.captureTargets) { id, image in
                    model.setThumbnail(image, for: id, session: session)
                }
            } catch {
                model.setFailure("Couldn't list windows: \(error.localizedDescription)", session: session)
            }
        }
    }

    private func handle(_ key: OverlayKey) {
        switch key {
        case .up: model.moveHighlight(by: -1)
        case .down: model.moveHighlight(by: 1)
        case .select:
            if let window = model.highlightedWindow { select(window) }
        case .escape: overlay.hide()
        }
    }

    private func select(_ window: WindowInfo) {
        overlay.hide()
        switcher.switchTo(window)
    }

    private func close(_ window: WindowInfo) {
        guard PermissionManager.hasAccessibility else {
            // Close first; the overlay would cover System Settings.
            overlay.hide()
            PermissionManager.requestAccessibility()
            return
        }
        guard model.beginClosing(window.id) else { return }
        let session = model.session
        Task {
            let result = await closer.close(window)
            // The overlay may have been dismissed or reopened meanwhile.
            guard overlay.isVisible, model.session == session else { return }
            model.endClosing(window.id, session: session)
            switch result {
            case .closed:
                model.removeWindow(window.id, session: session)
                overlay.refocus()
            case .stillOpen:
                // Probably asking to save; the overlay would cover the dialog.
                select(window)
            case .unavailable:
                NSSound.beep()
            }
        }
    }
}
