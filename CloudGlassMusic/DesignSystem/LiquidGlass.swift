import SwiftUI

// MARK: - Apple Music Palette
enum AppTheme {
    /// Apple Music signature vibrant coral-red accent
    static let accent = Color(red: 0.98, green: 0.14, blue: 0.23)
    static let secondaryAccent = Color(red: 0.99, green: 0.34, blue: 0.42)
}

// MARK: - Adaptive Liquid Glass Modifiers
/// Uses native iOS 26 Liquid Glass APIs (`glassEffect(_:in:)`, `GlassEffectContainer`)
/// and provides a high-craft specular refractive glass fallback on iOS 18–25.
struct AdaptiveLiquidGlassModifier<S: Shape>: ViewModifier {
    let shape: S
    let tint: Color?
    let interactive: Bool
    let isClear: Bool

    func body(content: Content) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            content.glassEffect(resolvedGlass, in: shape)
        } else {
            fallbackGlass(content)
        }
        #else
        fallbackGlass(content)
        #endif
    }

    #if compiler(>=6.2)
    @available(iOS 26.0, *)
    private var resolvedGlass: Glass {
        var glass: Glass = isClear ? .clear : .regular
        if let tint {
            glass = glass.tint(tint)
        }
        if interactive {
            glass = glass.interactive()
        }
        return glass
    }
    #endif

    @ViewBuilder
    private func fallbackGlass(_ content: Content) -> some View {
        content
            .background {
                ZStack {
                    shape.fill(isClear ? .thinMaterial : .ultraThinMaterial)

                    if let tint {
                        shape.fill(tint.opacity(0.22))
                    }

                    // Top-left specular highlight simulating optical glass refraction
                    shape.fill(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.32),
                                Color.white.opacity(0.06),
                                Color.clear,
                                Color.white.opacity(0.10)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .blendMode(.plusLighter)

                    // Fresnel rim highlight
                    shape.strokeBorder(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.65),
                                Color.white.opacity(0.18),
                                Color.white.opacity(0.06),
                                Color.white.opacity(0.35)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 0.9
                    )
                }
            }
            .shadow(color: Color.black.opacity(0.18), radius: 16, x: 0, y: 8)
    }
}

extension View {
    /// Applies Liquid Glass surface styling to any view.
    func liquidGlass<S: Shape>(
        in shape: S,
        tint: Color? = nil,
        interactive: Bool = false,
        clear: Bool = false
    ) -> some View {
        modifier(AdaptiveLiquidGlassModifier(shape: shape, tint: tint, interactive: interactive, isClear: clear))
    }

    /// Convenience capsule Liquid Glass modifier for Apple Music pills & controls.
    func liquidGlassCapsule(
        tint: Color? = nil,
        interactive: Bool = true,
        clear: Bool = false
    ) -> some View {
        liquidGlass(in: Capsule(), tint: tint, interactive: interactive, clear: clear)
    }

    /// Convenience rounded rectangle Liquid Glass modifier for cards & mini-player.
    func liquidGlassCard(
        cornerRadius: CGFloat = 24,
        tint: Color? = nil,
        interactive: Bool = false
    ) -> some View {
        liquidGlass(
            in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous),
            tint: tint,
            interactive: interactive
        )
    }
}

// MARK: - Adaptive Glass Container
/// Wraps sibling Liquid Glass controls in `GlassEffectContainer` on iOS 26+
/// so adjacent glass elements share optical sampling and fluid morphing.
struct AdaptiveGlassContainer<Content: View>: View {
    let spacing: CGFloat
    @ViewBuilder let content: () -> Content

    init(spacing: CGFloat = 16, @ViewBuilder content: @escaping () -> Content) {
        self.spacing = spacing
        self.content = content
    }

    var body: some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            GlassEffectContainer(spacing: spacing) {
                content()
            }
        } else {
            content()
        }
        #else
        content()
        #endif
    }
}

// MARK: - Dynamic Liquid Ambient Backdrop (Now Playing)
/// Animated multi-point MeshGradient inspired by Apple Music's dynamic cover aura.
struct LiquidAmbientBackdrop: View {
    let seed: Int
    @State private var animate = false

    private var palette: [Color] {
        let palettes: [[Color]] = [
            [
                Color(red: 0.48, green: 0.10, blue: 0.24),
                Color(red: 0.85, green: 0.16, blue: 0.28),
                Color(red: 0.16, green: 0.08, blue: 0.28),
                Color(red: 0.10, green: 0.14, blue: 0.34),
                Color(red: 0.62, green: 0.18, blue: 0.44),
                Color(red: 0.07, green: 0.07, blue: 0.14)
            ],
            [
                Color(red: 0.09, green: 0.28, blue: 0.46),
                Color(red: 0.18, green: 0.48, blue: 0.58),
                Color(red: 0.10, green: 0.12, blue: 0.28),
                Color(red: 0.24, green: 0.16, blue: 0.46),
                Color(red: 0.08, green: 0.34, blue: 0.42),
                Color(red: 0.05, green: 0.07, blue: 0.14)
            ],
            [
                Color(red: 0.56, green: 0.26, blue: 0.10),
                Color(red: 0.78, green: 0.22, blue: 0.26),
                Color(red: 0.24, green: 0.10, blue: 0.20),
                Color(red: 0.14, green: 0.10, blue: 0.18),
                Color(red: 0.46, green: 0.18, blue: 0.32),
                Color(red: 0.08, green: 0.06, blue: 0.10)
            ],
            [
                Color(red: 0.12, green: 0.36, blue: 0.30),
                Color(red: 0.22, green: 0.44, blue: 0.52),
                Color(red: 0.10, green: 0.16, blue: 0.26),
                Color(red: 0.18, green: 0.24, blue: 0.38),
                Color(red: 0.08, green: 0.28, blue: 0.26),
                Color(red: 0.05, green: 0.08, blue: 0.12)
            ]
        ]
        return palettes[abs(seed) % palettes.count]
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            let dx = Float(sin(t * 0.35) * 0.12)
            let dy = Float(cos(t * 0.28) * 0.12)

            MeshGradient(
                width: 3,
                height: 3,
                points: [
                    [0.0, 0.0], [0.5 + dx * 0.5, 0.0], [1.0, 0.0],
                    [0.0, 0.5 + dy * 0.4], [0.5 + dx, 0.5 + dy], [1.0, 0.5 - dy * 0.4],
                    [0.0, 1.0], [0.5 - dx * 0.5, 1.0], [1.0, 1.0]
                ],
                colors: [
                    palette[0], palette[1], palette[2],
                    palette[3], palette[4], palette[0],
                    palette[5], palette[3], palette[5]
                ]
            )
            .ignoresSafeArea()
            .overlay(Color.black.opacity(0.24).ignoresSafeArea())
        }
    }
}

// MARK: - Artwork Async Image with Glass Sheen
struct ArtworkImage: View {
    let url: URL?
    let cornerRadius: CGFloat
    var placeholderSymbol: String = "music.note"

    var body: some View {
        AsyncImage(url: url) { phase in
            switch phase {
            case .success(let image):
                image
                    .resizable()
                    .scaledToFill()
            case .failure, .empty:
                ZStack {
                    LinearGradient(
                        colors: [
                            Color(white: 0.22),
                            Color(white: 0.12)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    Image(systemName: placeholderSymbol)
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.45))
                }
            @unknown default:
                Color.secondary.opacity(0.2)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .strokeBorder(.white.opacity(0.16), lineWidth: 0.6)
        }
    }
}
