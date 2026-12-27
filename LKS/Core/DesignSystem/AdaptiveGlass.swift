import SwiftUI

struct AdaptiveGlassPanel<Content: View>: View {
    var cornerRadius: CGFloat = 22
    var fallbackColor: Color
    @ViewBuilder var content: Content

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
    }

    var body: some View {
        Group {
            if reduceTransparency {
                content.background(fallbackColor, in: shape)
            } else {
                content.glassEffect(.regular, in: shape)
            }
        }
        .overlay {
            if contrast == .increased {
                shape
                    .stroke(.primary, lineWidth: 1)
                    .allowsHitTesting(false)
            }
        }
    }
}
