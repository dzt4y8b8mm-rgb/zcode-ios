import SwiftUI

/// 玻璃层：材质 + 顶部高光 + 细描边 + 柔和落影。
/// 注意：玻璃必须用 background 语义绘制，不能拿 ZStack 包内容——
/// Shape 会接受父级全部可用空间，ZStack 会把布局撑成满屏（0.1.0 的真实 bug）。
struct GlassShape<S: InsettableShape>: View {
    var shape: S
    var material: Material = .ultraThinMaterial
    var tint: Color = .white
    var tintOpacity: Double = 0.04
    var strokeOpacity: Double = 0.16
    var shadowRadius: CGFloat = 18

    var body: some View {
        shape
            .fill(material)
            .overlay(shape.fill(tint.opacity(tintOpacity)))
            .overlay(
                shape.strokeBorder(
                    LinearGradient(
                        colors: [.white.opacity(strokeOpacity + 0.10), .white.opacity(strokeOpacity * 0.4)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 0.7
                )
            )
            .shadow(color: .black.opacity(0.28), radius: shadowRadius, y: shadowRadius * 0.5)
    }
}

struct GlassCard<Content: View>: View {
    var corner: CGFloat = 22
    @ViewBuilder var content: Content

    var body: some View {
        content.background {
            GlassShape(shape: RoundedRectangle(cornerRadius: corner, style: .continuous))
        }
    }
}

struct GlassCapsule<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        content.background {
            GlassShape(shape: Capsule(), shadowRadius: 10)
        }
    }
}

struct GlassBar<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        content.background {
            Rectangle()
                .fill(.ultraThinMaterial)
                .overlay(Rectangle().fill(Palette.ink.opacity(0.35)))
        }
    }
}

extension View {
    func glassCard(corner: CGFloat = 22) -> some View {
        self.background {
            GlassShape(shape: RoundedRectangle(cornerRadius: corner, style: .continuous))
        }
    }
}
