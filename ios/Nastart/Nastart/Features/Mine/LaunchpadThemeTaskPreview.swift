import SwiftUI

enum LaunchpadThemePreviewScope: String, CaseIterable, Identifiable {
    case favorites, resources, attention

    var id: Self { self }
    var title: LocalizedStringKey { LocalizedStringKey("mine.theme.sample.scope." + rawValue) }

    var symbol: String {
        switch self {
        case .favorites: "star"
        case .resources: "server.rack"
        case .attention: "bell"
        }
    }
}

enum LaunchpadThemePreviewLayout {
    static func usesSplit(theme: LaunchpadTheme, width: CGFloat, accessibility: Bool) -> Bool {
        theme == .commandCenter && width >= 560 && !accessibility
    }
}

struct LaunchpadThemeTaskPreview: View {
    let theme: LaunchpadTheme
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var textSize
    @AccessibilityFocusState private var focused: Focus?
    @State private var width: CGFloat = 0
    @State private var scope: LaunchpadThemePreviewScope = .favorites
    @State private var season = 1
    @State private var showsSeries = false

    private enum Focus: Hashable { case series, detail }

    private var stacked: Bool { theme == .commandCenter }
    private var glass: Bool { theme == .glassDeck }
    private var splits: Bool {
        LaunchpadThemePreviewLayout.usesSplit(theme: theme, width: width, accessibility: textSize.isAccessibilitySize)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("mine.theme.sample.title")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)

            if showsSeries {
                seriesDetail
            } else if splits {
                HStack(alignment: .top, spacing: 16) {
                    scopeList.frame(width: 205)
                    sampleContent.frame(maxWidth: .infinity, alignment: .leading)
                }
            } else {
                scopeList
                sampleContent
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            if glass {
                LinearGradient(colors: AppTheme.glassColors(dark: scheme == .dark),
                               startPoint: .topLeading, endPoint: .bottomTrailing)
            } else {
                AppTheme.groupedBackground
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: glass ? 24 : 14))
        .overlay {
            RoundedRectangle(cornerRadius: glass ? 24 : 14).strokeBorder(AppTheme.hairline)
                .allowsHitTesting(false)
        }
        .background {
            GeometryReader { proxy in
                Color.clear
                    .onAppear { width = proxy.size.width }
                    .onChange(of: proxy.size.width) { width = $0 }
            }
        }
    }

    private var scopeList: some View {
        let layout = stacked || textSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 2))
            : AnyLayout(HStackLayout(spacing: 4))
        return layout {
            ForEach(LaunchpadThemePreviewScope.allCases) { choice in
                Button {
                    scope = choice
                } label: {
                    HStack(spacing: 7) {
                        Label { Text(choice.title) } icon: { Image(systemName: choice.symbol) }
                        if choice == scope {
                            Image(systemName: "checkmark").accessibilityHidden(true)
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: stacked ? .leading : .center)
                    .padding(.horizontal, 8)
                    .background(choice == scope ? AppTheme.pillFillSubtle : .clear,
                                in: RoundedRectangle(cornerRadius: 8))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(choice == scope ? .isSelected : [])
                .accessibilityIdentifier("mine.theme.sample.scope." + choice.rawValue)
            }
        }
        .font(.subheadline)
        .padding(4)
        .background(AppTheme.secondarySurface.opacity(stacked || glass ? 0.8 : 0.35),
                    in: RoundedRectangle(cornerRadius: glass ? 14 : 9))
    }

    private var sampleContent: some View {
        VStack(alignment: .leading, spacing: 8) {
            if stacked { Text(scope.title).font(.subheadline.weight(.semibold)).accessibilityAddTraits(.isHeader) }
            switch scope {
            case .favorites:
                Button {
                    showsSeries = true
                    focused = .detail
                } label: {
                    sampleRow("mine.theme.sample.series", detail: "mine.theme.sample.series.detail", symbol: "square.grid.2x2")
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("mine.theme.sample.series")
                .accessibilityFocused($focused, equals: .series)
            case .resources:
                sampleRow("mine.theme.sample.storage", detail: "mine.theme.sample.storage.detail", symbol: "internaldrive")
            case .attention:
                sampleRow("mine.theme.sample.reminder", detail: "mine.theme.sample.reminder.detail", symbol: "calendar.badge.clock")
            }
        }
    }

    private var seriesDetail: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button {
                showsSeries = false
                focused = .series
            } label: {
                Label("mine.theme.sample.back", systemImage: "chevron.backward")
                    .frame(minHeight: 44)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("mine.theme.sample.back")
            Text("mine.theme.sample.series")
                .font(.title3.weight(.semibold))
                .accessibilityAddTraits(.isHeader)
                .accessibilityFocused($focused, equals: .detail)

            let layout = splits ? AnyLayout(HStackLayout(alignment: .top, spacing: 16))
                : AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            layout {
                VStack(spacing: 4) {
                    ForEach(1...2, id: \.self) { number in
                        Button {
                            season = number
                        } label: {
                            HStack {
                                Text("mine.theme.sample.season \(number)")
                                Spacer(minLength: 8)
                                if season == number { Image(systemName: "checkmark").accessibilityHidden(true) }
                            }
                            .padding(.horizontal, 10)
                            .frame(minHeight: 44)
                            .background(season == number ? AppTheme.pillFillSubtle : .clear,
                                        in: RoundedRectangle(cornerRadius: 8))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(season == number ? .isSelected : [])
                        .accessibilityIdentifier("mine.theme.sample.season.\(number)")
                    }
                }
                .frame(maxWidth: splits ? 205 : .infinity)
                sampleRow(season == 1 ? "mine.theme.sample.episode.one" : "mine.theme.sample.episode.two",
                          detail: "mine.theme.sample.episode.detail", symbol: "doc.text")
                    .accessibilityIdentifier("mine.theme.sample.episode.\(season)")
            }
        }
    }

    private func sampleRow(_ title: LocalizedStringKey, detail: LocalizedStringKey, symbol: String) -> some View {
        HStack(spacing: AppTheme.informationRowGap) {
            NastartRowIcon(symbol: symbol)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).nastartTextRole(.rowTitle)
                Text(detail).nastartTextRole(.helperStatus).foregroundStyle(AppTheme.secondaryInk)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, AppTheme.cardHorizontalInset)
        .padding(.vertical, AppTheme.cardVerticalInset)
        .frame(minHeight: AppTheme.twoLineRowMinHeight, alignment: .leading)
        .background(AppTheme.secondarySurface.opacity(glass ? 0.72 : 1),
                    in: RoundedRectangle(cornerRadius: AppTheme.cardRowCornerRadius, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: AppTheme.cardRowCornerRadius, style: .continuous)
                .stroke(AppTheme.hairline, lineWidth: 0.75)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}
