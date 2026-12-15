#if os(iOS) || os(tvOS)
import SwiftUI
import UIKit

public struct AudioNowPlayingBackdrop: View {
    let artwork: UIImage?
    let primary: Color
    let secondary: Color
    let accent: Color
    let isPlaying: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    public init(artwork: UIImage?, primary: Color, secondary: Color, accent: Color, isPlaying: Bool) {
        self.artwork = artwork; self.primary = primary; self.secondary = secondary
        self.accent = accent; self.isPlaying = isPlaying
    }

    public var body: some View {
        let moves = isPlaying && !reduceMotion && scenePhase == .active
        GeometryReader { geometry in
            ZStack {
                LinearGradient(colors: [primary, secondary, .black], startPoint: .topLeading, endPoint: .bottomTrailing)
                if let artwork {
                    Image(uiImage: artwork)
                        .resizable().scaledToFill()
                        .frame(width: geometry.size.width, height: geometry.size.height)
                        .scaleEffect(1.22)
                        .blur(radius: 50)
                        .saturation(1.15)
                        .opacity(0.52)
                        .id(ObjectIdentifier(artwork))
                        .transition(.opacity)
                }
                TimelineView(.animation(minimumInterval: 1.0 / 20, paused: !moves)) { timeline in
                    let phase = reduceMotion ? 0 : timeline.date.timeIntervalSinceReferenceDate * 0.14
                    RadialGradient(colors: [accent.opacity(0.35), .clear],
                        center: UnitPoint(x: 0.38 + sin(phase) * 0.15, y: 0.28 + cos(phase) * 0.10),
                        startRadius: 0, endRadius: max(geometry.size.width, geometry.size.height) * 0.75)
                }
                LinearGradient(colors: [.black.opacity(0.32), .black.opacity(0.76)], startPoint: .top, endPoint: .bottom)
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
            .clipped()
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.45), value: artwork.map(ObjectIdentifier.init))
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
#endif
