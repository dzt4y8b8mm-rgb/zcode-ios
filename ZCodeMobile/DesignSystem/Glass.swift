import SwiftUI

/// 玻璃层：材质 + 顶部高光 + 细描边 + 柔和落影。
/// 系统 Liquid Glass 的 API 在不同 SDK 上签名会变，这里用材质组合做出同一种观感，
/// 保证工程在任何 Xcode 版本都能编译；后续若确认原生 API 可用，只需替换本文件。
struct GlassShape<S: Shape>: View {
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
        ZStack {
            GlassShape(shape: RoundedRectangle(cornerRadius: corner, style: .continuous))
            content
        }
    }
}

struct GlassCapsule<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        ZStack {
            GlassShape(shape: Capsule(), shadowRadius: 10)
            content
        }
    }
}

/// 顶栏与底栏用的薄层：不投影，避免滚动时出现脏边。
struct GlassBar<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        ZStack {
            Rectangle()
                .fill(.ultraThinMaterial)
                .overlay(Rectangle().fill(Palette.ink.opacity(0.35)))
            content
        }
    }
}

extension View {
    func glassCard(corner: CGFloat = 22) -> some View {
        ZStack {
            GlassShape(shape: RoundedRectangle(cornerRadius: corner, style: .continuous))
            self
        }
    }
}
