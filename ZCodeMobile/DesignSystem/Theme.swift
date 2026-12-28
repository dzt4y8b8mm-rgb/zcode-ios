import SwiftUI

enum Palette {
    // 深色是主基调：桌面 ZCode 是深色工作台，手机端沿用同一视觉语气。
    static let ink       = Color(red: 0.055, green: 0.058, blue: 0.063)
    static let inkSoft   = Color(red: 0.098, green: 0.102, blue: 0.110)
    static let paper     = Color(red: 0.945, green: 0.949, blue: 0.957)
    static let accent    = Color(red: 0.42, green: 0.63, blue: 1.00)
    static let accentDim = Color(red: 0.30, green: 0.45, blue: 0.78)
    static let mint      = Color(red: 0.42, green: 0.86, blue: 0.72)
    static let amber     = Color(red: 1.00, green: 0.76, blue: 0.36)
    static let rose      = Color(red: 1.00, green: 0.46, blue: 0.52)
    static let violet    = Color(red: 0.63, green: 0.55, blue: 1.00)

    static let hairline  = Color.white.opacity(0.10)
    static let hairlineStrong = Color.white.opacity(0.18)
    static let textPrimary   = Color.white.opacity(0.94)
    static let textSecondary = Color.white.opacity(0.56)
    static let textTertiary  = Color.white.opacity(0.34)
}

extension Font {
    static func mono(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
    }
}

/// 背景：一层深底 + 两团低饱和光晕，给玻璃层提供可透出的色彩。
struct AmbientBackground: View {
    var body: some View {
        ZStack {
            Palette.ink
            GeometryReader { geo in
                Circle()
                    .fill(Palette.accent.opacity(0.20))
                    .frame(width: geo.size.width * 0.9)
                    .blur(radius: 90)
                    .offset(x: -geo.size.width * 0.25, y: -geo.size.height * 0.32)
                Circle()
                    .fill(Palette.violet.opacity(0.14))
                    .frame(width: geo.size.width * 0.8)
                    .blur(radius: 100)
                    .offset(x: geo.size.width * 0.35, y: geo.size.height * 0.16)
                Circle()
                    .fill(Palette.mint.opacity(0.07))
                    .frame(width: geo.size.width * 0.7)
                    .blur(radius: 110)
                    .offset(x: -geo.size.width * 0.1, y: geo.size.height * 0.55)
            }
            .ignoresSafeArea()
        }
        .ignoresSafeArea()
    }
}
