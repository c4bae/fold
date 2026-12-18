import SwiftUI

/// One window as a wide, short translucent row: app icon, title and a close
/// button.
struct StripView: View {
    let window: WindowInfo
    let isHighlighted: Bool
    let isClosing: Bool
    let height: CGFloat
    let onClose: () -> Void

    private static let closeButtonInset: CGFloat = 14

    var body: some View {
        HStack(spacing: 12) {
            if let icon = window.icon {
                Image(nsImage: icon)
                    .resizable()
                    .frame(width: 32, height: 32)
            }
            Text(window.displayTitle)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(.white)
                .lineLimit(1)
                .truncationMode(.tail)
            Spacer(minLength: 0)
        }
        .padding(.leading, 20)
        // Room for the close button, so long titles truncate before it.
        .padding(.trailing, Self.closeButtonInset + CloseButton.size + 8)
        .frame(maxWidth: .infinity)
        .frame(height: height)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(.white)
                // Scoped to the opacity: animating the whole row would also
                // slide it when the list shifts after a window is closed.
                .animation(.easeOut(duration: 0.08)) { fill in
                    fill.opacity(isHighlighted ? 0.22 : 0.08)
                }
        )
        // Rasterize on the GPU; otherwise SwiftUI redraws the row (including
        // rescaling the icon) on the CPU every animation frame.
        .drawingGroup()
        .contentShape(RoundedRectangle(cornerRadius: 12))
        // Outside the drawing group, which is for the static row content.
        .overlay(alignment: .trailing) {
            CloseButton(action: onClose)
                .padding(.trailing, Self.closeButtonInset)
        }
        .opacity(isClosing ? 0.5 : 1)
    }
}

private struct CloseButton: View {
    static let size: CGFloat = 28

    let action: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            Image(systemName: "xmark")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.white.opacity(isHovered ? 1 : 0.45))
                .frame(width: Self.size, height: Self.size)
                .background(Circle().fill(.white.opacity(isHovered ? 0.18 : 0)))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .accessibilityLabel("Close window")
    }
}
