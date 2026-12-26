#if os(iOS)
import SwiftUI
import UIKit

/// Semantic text roles shared by the iOS app and the media library.
public enum MediaTextRole {
    case navigationTitle, sectionTitle, rowTitle, body, helperStatus, metadata

    public func pointSize(regularPad: Bool) -> CGFloat {
        switch self {
        case .navigationTitle: regularPad ? 19 : 17
        case .sectionTitle: regularPad ? 17 : 16
        case .rowTitle, .body: regularPad ? 18 : 17
        case .helperStatus: regularPad ? 16 : 15
        case .metadata: regularPad ? 14 : 13
        }
    }

    fileprivate var textStyle: Font.TextStyle {
        switch self {
        case .navigationTitle: .headline
        case .sectionTitle: .callout
        case .rowTitle, .body: .body
        case .helperStatus: .subheadline
        case .metadata: .footnote
        }
    }

    fileprivate var weight: Font.Weight {
        switch self {
        case .navigationTitle: .semibold
        case .sectionTitle: .medium
        case .rowTitle, .body, .helperStatus, .metadata: .regular
        }
    }
}

private struct MediaTextRoleModifier: ViewModifier {
    let role: MediaTextRole
    let weight: Font.Weight?
    @Environment(\.horizontalSizeClass) private var widthClass

    func body(content: Content) -> some View {
        let regularPad = UIDevice.current.userInterfaceIdiom == .pad && widthClass == .regular
        content.modifier(ScaledMediaFont(role: role, regularPad: regularPad, weight: weight))
    }
}

private struct ScaledMediaFont: ViewModifier {
    @ScaledMetric private var size: CGFloat
    let weight: Font.Weight

    init(role: MediaTextRole, regularPad: Bool, weight: Font.Weight?) {
        _size = ScaledMetric(wrappedValue: role.pointSize(regularPad: regularPad), relativeTo: role.textStyle)
        self.weight = weight ?? role.weight
    }

    func body(content: Content) -> some View {
        content.font(.system(size: size, weight: weight))
    }
}

public extension View {
    func mediaTextRole(_ role: MediaTextRole, weight: Font.Weight? = nil) -> some View {
        modifier(MediaTextRoleModifier(role: role, weight: weight))
    }
}
#endif
