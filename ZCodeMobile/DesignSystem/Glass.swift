import SwiftUI

/// 全部用 iOS 26 官方 Liquid Glass（`glassEffect`），不再自绘材质、高光与描边。

struct GlassCard<Content: View>: View {
    var corner: CGFloat = 22
    @ViewBuilder var content: Content

    var body: some View {
        content.glassEffect(.regular, in: RoundedRectangle(cornerRadius: corner, style: .continuous))
    }
}

struct GlassCapsule<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        content.glassEffect(.regular, in: Capsule())
    }
}

struct GlassBar<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        content.glassEffect(.regular, in: Rectangle())
    }
}

extension View {
    func glassCard(corner: CGFloat = 22) -> some View {
        glassEffect(.regular, in: RoundedRectangle(cornerRadius: corner, style: .continuous))
    }

    func glassTint(corner: CGFloat = 22, _ color: Color) -> some View {
        glassEffect(.regular.tint(color), in: RoundedRectangle(cornerRadius: corner, style: .continuous))
    }
}
