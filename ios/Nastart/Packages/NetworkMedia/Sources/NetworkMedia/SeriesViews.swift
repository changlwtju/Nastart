#if os(iOS) || os(tvOS)
import SwiftUI
#if DEBUG && os(tvOS)
import OSLog
#endif
#if os(iOS)
import UIKit
#endif

@MainActor struct NetworkSeriesPage: View {
    let library: NetworkLibrary
    let series: MediaSeries
    @ObservedObject var model: NetworkLibrariesModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.networkAppearance) private var appearance
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var tmdbMatch: TMDBMatch?
    @State private var ambientPalette: MediaAmbientPalette = .fallback
    @State private var overviewExpanded = false
    @State private var selectedSeasonID: String?
    @State private var pushedSeason: MediaSeason?
    @State private var selectedEpisode: RemoteMediaEntry?
    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var widthClass
    @State private var preferredContentSizeCategory = UIApplication.shared.preferredContentSizeCategory
    #else
    @FocusState private var tvFocus: StackedSeriesTVFocus?
    @State private var lastTVSeasonID: String?
    @State private var lastTVEpisodePath: DAVPath?
    #endif

    private var effectiveAccessibilitySize: Bool {
        if let override = appearance.offlineDynamicTypeSize {
            return override.isAccessibilitySize
        }
        #if os(iOS)
        return typeSize.isAccessibilitySize || preferredContentSizeCategory.isAccessibilityCategory
        #else
        return typeSize.isAccessibilitySize
        #endif
    }

    var body: some View {
        let library = model.libraries.first { $0.id == self.library.id } ?? self.library
        let series = (model.catalogs[library.id] ?? []).compactMap(\.series).first { $0.id == self.series.id }
            ?? MediaSeries(id: self.series.id, title: self.series.title, folder: self.series.folder, files: [])
        let representative = series.files.first(where: { $0.metadata?.artwork != nil }) ?? series.files.first
        let year = series.info?.year ?? series.files.lazy.compactMap({ $0.metadata?.year }).first ?? tmdbMatch?.year
        let details = series.files.compactMap { $0.metadata?.details }
        let localGenres = uniqueValues(details.flatMap(\.genres))
        let localStudios = uniqueValues(details.flatMap(\.studios))
        let genres = localGenres.isEmpty ? (tmdbMatch?.genres ?? []) : localGenres
        let studios = localStudios.isEmpty ? (tmdbMatch?.studios ?? []) : localStudios
        let plotInfo = resolvePlot(series: series, tmdbMatch: tmdbMatch)
        let people = resolvePeople(series: series, details: details, tmdbMatch: tmdbMatch)
        let pills = [
            networkL("\(series.seasons.count) 季"),
            networkL("\(series.files.count) 个视频文件"),
            library.name
        ].filter { !$0.isEmpty }

        Group {
            if appearance.commandStyle {
                stackedBody(
                    library: library,
                    series: series,
                    representative: representative,
                    year: year,
                    genres: genres,
                    studios: studios,
                    pills: pills,
                    plotInfo: plotInfo,
                    people: people
                )
            } else {
                standardBody(
                    library: library,
                    series: series,
                    representative: representative,
                    year: year,
                    genres: genres,
                    studios: studios,
                    pills: pills,
                    plotInfo: plotInfo,
                    people: people
                )
            }
        }
        .task(id: model.tmdbEnabled ? series.tmdbLookup?.identity : nil) {
            let match = await model.tmdbMatch(series.tmdbLookup)
            guard !Task.isCancelled else { return }
            tmdbMatch = match
        }
        #if os(iOS)
        .onAppear { preferredContentSizeCategory = UIApplication.shared.preferredContentSizeCategory }
        .onReceive(NotificationCenter.default.publisher(for: UIContentSizeCategory.didChangeNotification)) { _ in
            preferredContentSizeCategory = UIApplication.shared.preferredContentSizeCategory
        }
        #endif
        .navigationDestination(isPresented: Binding(get: { pushedSeason != nil }, set: { if !$0 { pushedSeason = nil } })) {
            if let season = pushedSeason {
                NetworkSeasonPage(library: library, seriesID: series.id, seriesTitle: series.title, season: season, model: model)
                    .environment(\.networkAppearance, appearance)
                    .modifier(OfflineDynamicTypeModifier(size: appearance.offlineDynamicTypeSize))
            }
        }
        .navigationDestination(isPresented: Binding(get: { selectedEpisode != nil }, set: { if !$0 { selectedEpisode = nil } })) {
            if let file = selectedEpisode {
                NetworkLocalMediaDetail(library: library, file: file, group: nil, model: model)
                    .environment(\.networkAppearance, appearance)
                    .modifier(OfflineDynamicTypeModifier(size: appearance.offlineDynamicTypeSize))
            }
        }
    }

    private func standardBody(
        library: NetworkLibrary,
        series: MediaSeries,
        representative: RemoteMediaEntry?,
        year: Int?,
        genres: [String],
        studios: [String],
        pills: [String],
        plotInfo: (text: String, displayText: String)?,
        people: [MediaCredit]
    ) -> some View {
        GeometryReader { geometry in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    heroView(
                        library: library,
                        series: series,
                        representative: representative,
                        year: year,
                        genres: genres,
                        pills: pills,
                        plotInfo: plotInfo
                    )

                    VStack(alignment: .leading, spacing: 22) {
                        #if os(iOS)
                        if let plotInfo {
                            MediaDetailSection(title: Text("剧集简介")) {
                                MediaDetailSummary(plotInfo.displayText, lines: overviewExpanded ? nil : 6)
                                if plotInfo.text.count > 180 && !typeSize.isAccessibilitySize {
                                    Button(overviewExpanded ? "收起简介" : "展开简介") {
                                        withAnimation(.easeInOut(duration: 0.2)) { overviewExpanded.toggle() }
                                    }
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(appearance.accent)
                                }
                            }
                        }
                        #endif

                        MediaDetailSection(title: Text("选择季")) {
                            if series.seasons.isEmpty {
                                Text("本剧暂无剧集，可返回媒体库查看其他分类。").foregroundStyle(.secondary)
                            } else {
                                MediaSeasonShortcutBar {
                                    ForEach(series.seasons) { season in
                                        NavigationLink {
                                            NetworkSeasonPage(library: library, seriesID: series.id, seriesTitle: series.title, season: season, model: model)
                                                .environment(\.networkAppearance, appearance)
                                        } label: {
                                            Label(season.title, systemImage: season.number == 0 ? "sparkles.tv" : "rectangle.stack")
                                                .fixedSize(horizontal: true, vertical: false)
                                        }
                                        .buttonStyle(MediaLibraryCategoryStyle(selected: false, accent: appearance.accent))
                                        .accessibilityHint(Text(networkL("\(season.files.count) 个视频文件")))
                                        .accessibilityIdentifier("network.season.open")
                                    }
                                }
                            }
                        }

                        MediaDetailInformation(studios: studios) {
                            if !people.isEmpty {
                                MediaDetailSection(title: Text("演职人员")) {
                                    MediaDetailPeopleScroller {
                                        LazyHStack(alignment: .top, spacing: creditSpacing) {
                                            ForEach(Array(people.enumerated()), id: \.offset) { _, person in
                                                MediaDetailPersonCard(name: person.name, role: person.role) {
                                                    NetworkCreditPortrait(person: person, context: model.credits, model: model)
                                                }
                                            }
                                        }
                                    }
                                }
                                #if os(tvOS)
                                .focusSection()
                                #endif
                            }
                        } related: {
                            EmptyView()
                        } supplement: {
                            EmptyView()
                        }
                    }
                    #if os(iOS)
                    .frame(width: min(820, max(geometry.size.width - 36, 0)), alignment: .leading)
                    .padding(.horizontal, 18).padding(.top, 14).padding(.bottom, 36)
                    .frame(maxWidth: .infinity).zIndex(1)
                    #else
                    .padding(.horizontal, 84)
                    .padding(.top, 32)
                    .padding(.bottom, 68)
                    #endif
                }
                .frame(width: geometry.size.width, alignment: .leading)
            }
            .mediaDetailScrollContainer()
            #if os(iOS)
            .ignoresSafeArea(.container, edges: .top)
            .background { MediaAmbientBackdropCanvas(palette: ambientPalette) }
            .environment(\.colorScheme, .dark)
            #else
            .ignoresSafeArea(.container, edges: [.top, .horizontal])
            .background { Color(red: 0.04, green: 0.05, blue: 0.07).ignoresSafeArea() }
            .environment(\.colorScheme, .dark)
            #endif
        }
        #if os(iOS)
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        #else
        .navigationTitle("")
        .onExitCommand { dismiss() }
        #endif
    }

    private func activeSeason(in series: MediaSeries) -> MediaSeason? {
        if let selectedSeasonID,
           let matched = series.seasons.first(where: { $0.id == selectedSeasonID }) {
            return matched
        }
        return series.seasons.first
    }

    @ViewBuilder
    private func stackedBody(
        library: NetworkLibrary,
        series: MediaSeries,
        representative: RemoteMediaEntry?,
        year: Int?,
        genres: [String],
        studios: [String],
        pills: [String],
        plotInfo: (text: String, displayText: String)?,
        people: [MediaCredit]
    ) -> some View {
        let activeSeason = activeSeason(in: series)
        #if os(iOS)
        GeometryReader { geometry in
            let viewportWidth = geometry.size.width
            let usesColumns = UIDevice.current.userInterfaceIdiom == .pad && widthClass == .regular &&
                MediaInformationPageLayout.usesStackedColumns(
                    width: viewportWidth,
                    accessibilitySize: effectiveAccessibilitySize
                )
            ScrollView {
                Group {
                    if usesColumns {
                        HStack(alignment: .top, spacing: MediaInformationPageLayout.stackedColumnSpacing) {
                            VStack(alignment: .leading, spacing: 14) {
                                stackedSummaryCard(
                                    library: library,
                                    series: series,
                                    representative: representative,
                                    year: year,
                                    genres: genres,
                                    studios: studios,
                                    pills: pills,
                                    plotInfo: plotInfo
                                )
                                .accessibilityElement(children: .contain)
                                .accessibilityIdentifier("network.series.stacked.leading")
                                stackedSeasonSelectorCard(series: series, activeSeason: activeSeason, pushesSeason: false)
                            }
                            .frame(width: MediaInformationPageLayout.stackedLeadingWidth(for: viewportWidth), alignment: .leading)

                            VStack(alignment: .leading, spacing: 14) {
                                stackedEpisodesCard(library: library, season: activeSeason)
                                if !people.isEmpty {
                                    stackedCreditsCard(people: people)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    } else {
                        VStack(alignment: .leading, spacing: 14) {
                            stackedSummaryCard(
                                library: library,
                                series: series,
                                representative: representative,
                                year: year,
                                genres: genres,
                                studios: studios,
                                pills: pills,
                                plotInfo: plotInfo
                            )
                            stackedSeasonSelectorCard(series: series, activeSeason: activeSeason, pushesSeason: true)
                            if !people.isEmpty {
                                stackedCreditsCard(people: people)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .frame(maxWidth: MediaInformationPageLayout.maximumContentWidth, alignment: .leading)
                .padding(.horizontal, MediaInformationPageLayout.edge)
                .padding(.vertical, 16)
                .frame(maxWidth: .infinity)
            }
        }
        .modifier(NetworkPageStyle())
        .navigationTitle(series.title)
        .navigationBarTitleDisplayMode(.inline)
        #else
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                stackedSummaryCard(
                    library: library,
                    series: series,
                    representative: representative,
                    year: year,
                    genres: genres,
                    studios: studios,
                    pills: pills,
                    plotInfo: plotInfo
                )
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("network.series.stacked.leading")

                HStack(alignment: .top, spacing: 44) {
                    stackedTVSeasonSelectorCard(series: series, activeSeason: activeSeason)
                        .frame(width: 460, alignment: .leading)
                        .focusSection()

                    VStack(alignment: .leading, spacing: 22) {
                        stackedTVEpisodesCard(library: library, season: activeSeason)
                        if !people.isEmpty {
                            stackedCreditsCard(people: people)
                                .focusSection()
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .focusSection()
                }
            }
            .frame(maxWidth: 1680, alignment: .leading)
            .padding(.horizontal, 70)
            .padding(.vertical, 48)
            .frame(maxWidth: .infinity)
        }
        .modifier(NetworkPageStyle())
        .navigationTitle("")
        .onExitCommand { dismiss() }
        .onAppear {
            if selectedSeasonID == nil {
                selectedSeasonID = series.seasons.first?.id
            }
            if tvFocus == nil, let initial = activeSeason?.id ?? series.seasons.first?.id {
                Task { @MainActor in
                    await Task.yield()
                    tvFocus = .season(initial)
                }
            }
        }
        .onChange(of: tvFocus) { newFocus in
            if case .season(let id) = newFocus {
                selectedSeasonID = id
            }
        }
        .onChange(of: pushedSeason?.id) { current in
            if current == nil, let target = lastTVSeasonID {
                Task { @MainActor in
                    await Task.yield()
                    guard pushedSeason == nil else { return }
                    tvFocus = .season(target)
                }
            }
        }
        .onChange(of: selectedEpisode) { current in
            if current == nil, let path = lastTVEpisodePath {
                Task { @MainActor in
                    await Task.yield()
                    guard selectedEpisode == nil else { return }
                    tvFocus = .episode(path)
                }
            }
        }
        #endif
    }

    private func stackedSummaryCard(
        library: NetworkLibrary,
        series: MediaSeries,
        representative: RemoteMediaEntry?,
        year: Int?,
        genres: [String],
        studios: [String],
        pills: [String],
        plotInfo: (text: String, displayText: String)?
    ) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 14) {
                Group {
                    if let representative {
                        NetworkLocalPoster(
                            library: library,
                            file: representative,
                            model: model,
                            series: series.info,
                            seriesMode: true,
                            tmdb: series.tmdbLookup
                        )
                    } else {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(appearance.accent.opacity(0.14))
                            .overlay {
                                Image(systemName: "tv")
                                    .foregroundStyle(appearance.accent)
                            }
                    }
                }
                .frame(width: stackedPosterSize.width, height: stackedPosterSize.height)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

                VStack(alignment: .leading, spacing: 6) {
                    Text(series.title)
                        .font(stackedHeadingFont)
                        .foregroundStyle(.primary)
                    if let originalTitle = tmdbMatch?.originalTitle,
                       !originalTitle.isEmpty,
                       originalTitle != series.title {
                        Text(originalTitle)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    let summaryTags = ([year.map(String.init)] + genres.prefix(2).map(Optional.some) + pills.map(Optional.some))
                        .compactMap { $0 }
                        .filter { !$0.isEmpty }
                    if !summaryTags.isEmpty {
                        Text(summaryTags.joined(separator: " · "))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(stackedPadding)
            .background(appearance.accent.opacity(0.065))

            if let plotInfo {
                Divider()
                VStack(alignment: .leading, spacing: 8) {
                    Text("剧集简介")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(plotInfo.displayText)
                        .font(stackedBodyFont)
                        .foregroundStyle(.primary)
                        .lineLimit(overviewExpanded ? nil : 4)
                        .fixedSize(horizontal: false, vertical: true)
                    if plotInfo.text.count > 160 && !typeSize.isAccessibilitySize {
                        Button(overviewExpanded ? "收起简介" : "展开简介") {
                            overviewExpanded.toggle()
                        }
                        .font(.caption.weight(.medium))
                        .foregroundStyle(appearance.accent)
                    }
                }
                .padding(stackedPadding)
            }

            if !studios.isEmpty {
                Divider()
                Text(networkL("制作：") + studios.joined(separator: " · "))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(stackedPadding)
            }
        }
        .modifier(SeriesStackedPanelStyle(surface: appearance.surface, accent: appearance.accent))
    }

    #if os(iOS)
    private func stackedSeasonSelectorCard(
        series: MediaSeries,
        activeSeason: MediaSeason?,
        pushesSeason: Bool
    ) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Text("选择季")
                    .font(.subheadline.weight(.medium))
                Spacer()
                Text("\(series.seasons.count) 季")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(appearance.accent.opacity(0.065))

            Divider()

            if series.seasons.isEmpty {
                Text("本剧暂无剧集，可返回媒体库查看其他分类。")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding(14)
            } else {
                ForEach(series.seasons) { season in
                    let isSelected = activeSeason?.id == season.id
                    Button {
                        selectedSeasonID = season.id
                        if pushesSeason {
                            pushedSeason = season
                        }
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: season.number == 0 ? "sparkles.tv" : "rectangle.stack")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(appearance.accent)
                                .frame(width: 24, height: 24)
                                .background(appearance.accent.opacity(0.11), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                                .accessibilityHidden(true)
                            Text(season.title)
                                .font(.body.weight(.regular))
                                .foregroundStyle(.primary)
                            Spacer()
                            Text("\(season.files.count) 集")
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                            if isSelected {
                                Image(systemName: "checkmark")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(appearance.accent)
                            }
                            if pushesSeason {
                                Image(systemName: "chevron.right")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.tertiary)
                            }
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 11)
                        .frame(minHeight: 46)
                        .background(isSelected ? appearance.accent.opacity(pushesSeason ? 0.08 : 0.10) : .clear)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("network.season.open")
                    .accessibilityAddTraits(isSelected ? [.isSelected] : [])
                    if season.id != series.seasons.last?.id {
                        Divider().padding(.horizontal, 14)
                    }
                }
            }
        }
        .modifier(SeriesStackedPanelStyle(surface: appearance.surface, accent: appearance.accent))
    }

    private func stackedEpisodesCard(library: NetworkLibrary, season: MediaSeason?) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Text(season?.title ?? "剧集")
                    .font(.subheadline.weight(.medium))
                Spacer()
                if let season {
                    Text("\(season.files.count) 集")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(appearance.accent.opacity(0.065))
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("network.series.stacked.trailing")

            Divider()

            if let season, !season.files.isEmpty {
                ForEach(season.files) { file in
                    Button { selectedEpisode = file } label: {
                        MediaEpisodeRow(title: episodeTitle(file), subtitle: episodeSubtitle(file), accent: appearance.accent) {
                            NetworkLocalPoster(library: library, file: file, model: model, aspect: 16.0 / 9.0)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("network.episode.open")
                    if file.id != season.files.last?.id {
                        Divider().padding(.horizontal, 14)
                    }
                }
            } else {
                Text("本季暂无剧集，可返回查看其他季或分类。")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding(14)
            }
        }
        .modifier(SeriesStackedPanelStyle(surface: appearance.surface, accent: appearance.accent))
    }
    #else
    private func stackedTVSeasonSelectorCard(series: MediaSeries, activeSeason: MediaSeason?) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("选择季").font(.system(size: 30, weight: .semibold))
                Spacer()
                Text("\(series.seasons.count) 季")
                    .font(NetworkType.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            if series.seasons.isEmpty {
                Text("本剧暂无剧集，可返回媒体库查看其他分类。").foregroundStyle(.secondary)
            } else {
                ForEach(series.seasons) { season in
                    let isSelected = activeSeason?.id == season.id
                    Button {
                        lastTVSeasonID = season.id
                        selectedSeasonID = season.id
                        pushedSeason = season
                    } label: {
                        HStack(spacing: 14) {
                            Image(systemName: season.number == 0 ? "sparkles.tv" : "rectangle.stack")
                                .foregroundStyle(appearance.accent)
                            Text(season.title)
                                .font(.system(size: 26, weight: isSelected ? .semibold : .regular))
                            Spacer()
                            Text("\(season.files.count) 集")
                                .font(NetworkType.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                        .padding(.horizontal, 20)
                        .padding(.vertical, 16)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(isSelected ? appearance.accent.opacity(0.16) : .clear, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(NetworkTVActionStyle(inset: true))
                    .focused($tvFocus, equals: .season(season.id))
                    .accessibilityIdentifier("network.season.open")
                }
            }
        }
        .padding(22)
        .modifier(SeriesStackedPanelStyle(surface: appearance.surface, accent: appearance.accent))
    }

    private func stackedTVEpisodesCard(library: NetworkLibrary, season: MediaSeason?) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(season?.title ?? "剧集").font(.system(size: 30, weight: .semibold))
                Spacer()
                if let season {
                    Text("\(season.files.count) 集")
                        .font(NetworkType.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("network.series.stacked.trailing")
            if let season, !season.files.isEmpty {
                ForEach(Array(season.files.enumerated()), id: \.element.id) { index, file in
                    Button {
                        lastTVEpisodePath = file.path
                        selectedEpisode = file
                    } label: {
                        MediaEpisodeRow(title: episodeTitle(file), subtitle: episodeSubtitle(file), accent: appearance.accent) {
                            NetworkLocalPoster(library: library, file: file, model: model, aspect: 16.0 / 9.0)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                        #if DEBUG
                        .stackedEpisodeLayoutProbe("label")
                        #endif
                    }
                    .buttonStyle(NetworkTVActionStyle(inset: true, clipsLabel: false))
                    // Keep the styled button at its content height when the long stack offers less space.
                    .fixedSize(horizontal: false, vertical: true)
                    .focused($tvFocus, equals: .episode(file.path))
                    .accessibilityIdentifier("network.episode.open")
                    #if DEBUG
                    .stackedEpisodeLayoutProbe("button")
                    .stackedEpisodeProposalProbe("buttonOffer")
                    .environment(\.stackedEpisodeProbeRow, index + 1)
                    #endif
                }
            } else {
                Text("本季暂无剧集，可返回查看其他季或分类。").foregroundStyle(.secondary)
            }
        }
        .padding(22)
        .modifier(SeriesStackedPanelStyle(surface: appearance.surface, accent: appearance.accent, clipsContent: false))
        #if DEBUG
        .stackedEpisodeLayoutProbe("panel")
        .stackedEpisodeProposalProbe("panelOffer", fixtureHeight: StackedEpisodeProposalProbe.fixturePanelHeight)
        .environment(\.stackedEpisodeProbeRow, 0)
        #endif
    }
    #endif

    private func stackedCreditsCard(people: [MediaCredit]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("演职人员")
                .font(stackedSectionFont)
            MediaDetailPeopleScroller {
                LazyHStack(alignment: .top, spacing: creditSpacing) {
                    ForEach(Array(people.enumerated()), id: \.offset) { _, person in
                        MediaDetailPersonCard(name: person.name, role: person.role) {
                            NetworkCreditPortrait(person: person, context: model.credits, model: model)
                        }
                    }
                }
            }
        }
        .padding(stackedPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(SeriesStackedPanelStyle(surface: appearance.surface, accent: appearance.accent))
    }

    private var stackedPosterSize: CGSize {
        #if os(tvOS)
        CGSize(width: 150, height: 225)
        #else
        CGSize(width: 84, height: 126)
        #endif
    }

    private var stackedPadding: CGFloat {
        #if os(tvOS)
        22
        #else
        14
        #endif
    }

    private var stackedHeadingFont: Font {
        #if os(tvOS)
        .system(size: 32, weight: .semibold)
        #else
        .headline.weight(.medium)
        #endif
    }

    private var stackedSectionFont: Font {
        #if os(tvOS)
        .system(size: 30, weight: .semibold)
        #else
        .subheadline.weight(.medium)
        #endif
    }

    private var stackedBodyFont: Font {
        #if os(tvOS)
        .system(size: 24)
        #else
        .subheadline
        #endif
    }

    private func episodeTitle(_ file: RemoteMediaEntry) -> String {
        let metadata = file.metadata ?? MediaFilenameParser.identify(file.path)
        return metadata.title.isEmpty ? file.path.name : metadata.title
    }

    private func episodeSubtitle(_ file: RemoteMediaEntry) -> String {
        let metadata = file.metadata ?? MediaFilenameParser.identify(file.path)
        let number = metadata.episode ?? MediaFilenameParser.identify(file.path).episode
        return number.map { value in metadata.episodeEnd.map { networkL("第 \(value)–\($0) 集") } ?? networkL("第 \(value) 集") } ?? ""
    }

    @ViewBuilder
    private func heroView(
        library: NetworkLibrary,
        series: MediaSeries,
        representative: RemoteMediaEntry?,
        year: Int?,
        genres: [String],
        pills: [String],
        plotInfo: (text: String, displayText: String)?
    ) -> some View {
        #if os(tvOS)
        let heroAmbient = Color(red: 0.04, green: 0.05, blue: 0.07)
        let centered = false
        #else
        let heroAmbient = ambientPalette.primaryColor
        let centered = true
        #endif

        MediaCinemaDetailHero(ambientColor: heroAmbient) {
            if let representative {
                NetworkDetailBackdrop(
                    library: library,
                    file: representative,
                    model: model,
                    series: series.info,
                    tmdb: series.tmdbLookup
                ) { palette in
                    #if os(iOS)
                    if palette != ambientPalette {
                        withAnimation(.easeInOut(duration: 0.45)) { ambientPalette = palette }
                    }
                    #endif
                }
            } else {
                LinearGradient(
                    colors: [appearance.accent.opacity(0.28), Color.black.opacity(0.65)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            }
        } logo: {
            MediaEditorialTitleBlock(
                title: series.title,
                originalTitle: tmdbMatch?.originalTitle,
                centered: centered
            )
        } content: {
            #if os(tvOS)
            VStack(alignment: .leading, spacing: 18) {
                MediaEditorialSpecStrip(
                    rating: tmdbMatch?.rating,
                    yearOrDate: year.map(String.init),
                    duration: nil,
                    genres: Array(genres.prefix(4)),
                    pills: pills,
                    centered: false
                )
                if let tagline = tmdbMatch?.tagline, !tagline.isEmpty {
                    Text(tagline).font(.system(size: 24)).foregroundStyle(.white.opacity(0.84))
                }
                MediaEditorialOverview(plotInfo?.displayText, lines: overviewExpanded ? nil : 4)
                HStack(spacing: 16) {
                    if let firstSeason = series.seasons.first {
                        NavigationLink {
                            NetworkSeasonPage(library: library, seriesID: series.id, seriesTitle: series.title, season: firstSeason, model: model)
                                .environment(\.networkAppearance, appearance)
                        } label: {
                            Label(networkL("浏览\(firstSeason.title)"), systemImage: "rectangle.stack.fill")
                        }
                        .buttonStyle(MediaCinemaPrimaryButtonStyle(accent: appearance.accent))
                        .accessibilityIdentifier("network.season.first")
                    }
                    if let plotInfo, plotInfo.text.count > 180 {
                        Button {
                            withAnimation(.easeInOut(duration: 0.2)) { overviewExpanded.toggle() }
                        } label: {
                            Image(systemName: overviewExpanded ? "chevron.up" : "text.alignleft")
                        }
                        .buttonStyle(MediaCinemaCircleIconStyle())
                        .accessibilityLabel(Text(overviewExpanded ? "收起简介" : "展开简介"))
                    }
                }
            }
            #else
            MediaEditorialSpecStrip(
                rating: tmdbMatch?.rating,
                yearOrDate: year.map(String.init),
                duration: nil,
                genres: genres,
                pills: pills,
                centered: true
            )
            #endif
        }
        #if os(tvOS)
        .focusSection()
        #endif
    }

    private var creditSpacing: CGFloat {
        #if os(tvOS)
        28
        #else
        14
        #endif
    }

    private func resolvePlot(series: MediaSeries, tmdbMatch: TMDBMatch?) -> (text: String, displayText: String)? {
        if let plot = MediaDetailSummary.normalized(series.info?.plot) {
            return (plot, plot)
        }
        if let plot = MediaDetailSummary.normalized(tmdbMatch?.overview) {
            return (plot, plot)
        }
        if let plot = series.files.lazy.compactMap({ MediaDetailSummary.normalized($0.metadata?.plot) }).first {
            return (plot, networkL("首集简介：\(plot)"))
        }
        return nil
    }

    private func resolvePeople(series: MediaSeries, details: [LocalMediaDetails], tmdbMatch: TMDBMatch?) -> [MediaCredit] {
        var credits: [MediaCredit] = []
        let directorProfiles = tmdbMatch?.directorProfiles ?? [:]
        if let tmdbMatch {
            for director in tmdbMatch.directors {
                appendUniqueCredit(
                    MediaCredit(
                        name: director,
                        role: "导演",
                        imageID: nil,
                        imageTag: nil,
                        tmdbProfilePath: directorProfiles[director.lowercased()]
                    ),
                    to: &credits
                )
            }
            for person in tmdbMatch.cast {
                appendUniqueCredit(
                    MediaCredit(
                        name: person.name,
                        role: person.role,
                        imageID: nil,
                        imageTag: nil,
                        tmdbProfilePath: person.profilePath
                    ),
                    to: &credits
                )
            }
        }
        for detail in details {
            for person in detail.displayPeople {
                appendUniqueCredit(
                    MediaCredit(
                        name: person.name,
                        role: person.role,
                        imageID: nil,
                        imageTag: nil,
                        tmdbProfilePath: person.profilePath
                    ),
                    to: &credits
                )
            }
        }
        return Array(credits.prefix(18))
    }

    private func appendUniqueCredit(_ credit: MediaCredit, to result: inout [MediaCredit]) {
        if let index = result.firstIndex(where: { $0.name.caseInsensitiveCompare(credit.name) == .orderedSame }) {
            let existing = result[index]
            let roles = existing.role.components(separatedBy: " · ")
            let mergedRole = (!credit.role.isEmpty && !roles.contains(credit.role))
                ? (roles.filter { !$0.isEmpty } + [credit.role]).joined(separator: " · ")
                : existing.role
            result[index] = MediaCredit(
                name: existing.name,
                role: mergedRole,
                imageID: existing.imageID ?? credit.imageID,
                imageTag: existing.imageTag ?? credit.imageTag,
                tmdbProfilePath: existing.tmdbProfilePath ?? credit.tmdbProfilePath
            )
        } else {
            result.append(credit)
        }
    }
}

private func uniqueValues(_ values: [String]) -> [String] {
    var seen = Set<String>()
    return values.filter { seen.insert($0).inserted }
}

@MainActor private struct NetworkSeasonPage: View {
    let library: NetworkLibrary
    let seriesID: String
    let seriesTitle: String
    let season: MediaSeason
    @ObservedObject var model: NetworkLibrariesModel
    @State private var selected: RemoteMediaEntry?
    @Environment(\.networkAppearance) private var appearance
    #if os(tvOS)
    @AppStorage(MediaPosterGridLayout.televisionDensityPreference) private var posterDensity = MediaPosterGridLayout.defaultTelevisionDensity
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.dismiss) private var dismiss
    @FocusState private var focusedEpisode: DAVPath?
    @State private var lastOpenedEpisodePath: DAVPath?
    #endif
    var body: some View {
        let library = model.libraries.first { $0.id == self.library.id } ?? self.library
        let currentSeries = (model.catalogs[library.id] ?? []).compactMap(\.series).first { $0.id == seriesID }
        let season = currentSeries?.seasons.first { $0.number == self.season.number } ?? MediaSeason(number: self.season.number, files: [])
        Group {
            #if os(tvOS)
            GeometryReader { geometry in
                let layout = MediaPosterGridLayout.television(viewportWidth: geometry.size.width,
                    density: posterDensity, accessibility: typeSize.isAccessibilitySize)
                ScrollView {
                    VStack(alignment: .leading, spacing: 35) {
                        MediaLibraryHeading(title: "\(seriesTitle) · \(season.title)", subtitle: "")
                        if season.files.isEmpty { Text("本季暂无剧集，可返回查看其他季或分类。").foregroundStyle(.secondary) }
                        MediaPosterGrid(layout: layout) {
                            ForEach(season.files) { file in
                                Button {
                                    lastOpenedEpisodePath = file.path
                                    selected = file
                                } label: {
                                    MediaPosterCard(title: episodeTitle(file), subtitle: episodeSubtitle(file),
                                        aspect: 16.0 / 9.0, accent: appearance.accent) {
                                        NetworkLocalPoster(library: library, file: file, model: model, aspect: 16.0 / 9.0)
                                    }.frame(width: max(1, layout.itemWidth - 20), alignment: .topLeading)
                                }.buttonStyle(MediaPosterFocusStyle(accent: appearance.accent))
                                    .focused($focusedEpisode, equals: file.path)
                                    .accessibilityIdentifier("network.episode.open")
                            }
                        }.accessibilityIdentifier("network.season.episodeGrid").accessibilityValue("\(layout.columns) 列")
                    }.frame(width: layout.contentWidth, alignment: .leading)
                        .padding(.vertical, 70).frame(maxWidth: .infinity)
                }
            }.modifier(NetworkPageStyle()).navigationTitle("")
                .onExitCommand { dismiss() }
                .onChange(of: selected) { current in
                    if current == nil, let path = lastOpenedEpisodePath {
                        Task { @MainActor in
                            await Task.yield()
                            guard selected == nil else { return }
                            focusedEpisode = path
                        }
                    }
                }
            #else
            if appearance.commandStyle {
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        HStack(spacing: 8) {
                            Text("剧集")
                                .font(.subheadline.weight(.medium))
                            Spacer()
                            Text("\(season.files.count) 集")
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(appearance.accent.opacity(0.065))

                        Divider()

                        if season.files.isEmpty {
                            Text("本季暂无剧集，可返回查看其他季或分类。")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .padding(14)
                        } else {
                            ForEach(season.files) { file in
                                Button { selected = file } label: {
                                    MediaEpisodeRow(title: episodeTitle(file), subtitle: episodeSubtitle(file), accent: appearance.accent) {
                                        NetworkLocalPoster(library: library, file: file, model: model, aspect: 16.0 / 9.0)
                                    }
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 10)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .accessibilityIdentifier("network.episode.open")
                                if file.id != season.files.last?.id {
                                    Divider().padding(.horizontal, 14)
                                }
                            }
                        }
                    }
                    .modifier(SeriesStackedPanelStyle(surface: appearance.surface, accent: appearance.accent))
                    .frame(maxWidth: MediaInformationPageLayout.maximumContentWidth, alignment: .leading)
                    .padding(.horizontal, MediaInformationPageLayout.edge)
                    .padding(.vertical, 16)
                    .frame(maxWidth: .infinity)
                }
                .modifier(NetworkPageStyle())
                .navigationTitle("\(seriesTitle) · \(season.title)")
                .navigationBarTitleDisplayMode(.inline)
            } else {
                NetworkContentPage(title: "\(seriesTitle) · \(season.title)") {
                    NetworkContentSection(title: "剧集") {
                        if season.files.isEmpty { Text("本季暂无剧集，可返回查看其他季或分类。").foregroundStyle(.secondary) }
                        ForEach(season.files) { file in
                            Button { selected = file } label: {
                                MediaEpisodeRow(title: episodeTitle(file), subtitle: episodeSubtitle(file), accent: appearance.accent) {
                                    NetworkLocalPoster(library: library, file: file, model: model, aspect: 16.0 / 9.0)
                                }.padding(.vertical, 8)
                            }.accessibilityIdentifier("network.episode.open")
                        }
                    }
                }
            }
            #endif
        }.navigationDestination(isPresented: Binding(get: { selected != nil }, set: { if !$0 { selected = nil } })) {
            if let file = selected {
                NetworkLocalMediaDetail(library: library, file: file, group: nil, model: model)
                    .environment(\.networkAppearance, appearance)
            }
        }
    }
    private func episodeTitle(_ file: RemoteMediaEntry) -> String {
        let metadata = file.metadata ?? MediaFilenameParser.identify(file.path)
        return metadata.title.isEmpty ? file.path.name : metadata.title
    }
    private func episodeSubtitle(_ file: RemoteMediaEntry) -> String {
        let metadata = file.metadata ?? MediaFilenameParser.identify(file.path)
        let number = metadata.episode ?? MediaFilenameParser.identify(file.path).episode
        return number.map { value in metadata.episodeEnd.map { networkL("第 \(value)–\($0) 集") } ?? networkL("第 \(value) 集") } ?? ""
    }
}

#if os(tvOS)
private enum StackedSeriesTVFocus: Hashable {
    case season(String)
    case episode(DAVPath)
}
#endif

private struct SeriesStackedPanelStyle: ViewModifier {
    let surface: AnyView
    let accent: Color
    var clipsContent = true

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        return Group {
            if clipsContent { content.background { surface }.clipShape(shape) }
            else { content.background { surface.clipShape(shape) } }
        }
        .overlay { shape.strokeBorder(accent.opacity(0.18), lineWidth: 1) }
    }
}

#if DEBUG && os(tvOS)
private enum StackedEpisodeProbeRowKey: EnvironmentKey {
    static let defaultValue: Int? = nil
}

extension EnvironmentValues {
    fileprivate var stackedEpisodeProbeRow: Int? {
        get { self[StackedEpisodeProbeRowKey.self] }
        set { self[StackedEpisodeProbeRowKey.self] = newValue }
    }
}

private struct StackedEpisodeLayoutProbe: ViewModifier {
    let part: String
    @Environment(\.stackedEpisodeProbeRow) private var row
    @Environment(\.isFocused) private var focused
    static let enabled = ProcessInfo.processInfo.arguments.contains("--stacked-episode-layout-trace")
    static let logger = Logger(subsystem: "com.changliwen.nastart.tv", category: "StackedEpisodeLayout")

    func body(content: Content) -> some View {
        if Self.enabled, let row {
            content.background {
                GeometryReader { proxy in
                    let frame = proxy.frame(in: .global)
                    Color.clear
                        .onAppear { record(row, frame) }
                        .onChange(of: frame) { record(row, $0) }
                        .onChange(of: focused) { _ in record(row, frame) }
                }
            }
        } else { content }
    }

    private func record(_ row: Int, _ frame: CGRect) {
        Self.logger.notice("row=\(row, privacy: .public) part=\(part, privacy: .public) focused=\(focused, privacy: .public) x=\(frame.minX, privacy: .public) y=\(frame.minY, privacy: .public) w=\(frame.width, privacy: .public) h=\(frame.height, privacy: .public)")
    }
}

private struct StackedEpisodeProposalProbe: Layout {
    let row: Int
    let part: String
    let fixtureHeight: CGFloat?

    static let fixturePanelHeight: CGFloat? = {
        let arguments = ProcessInfo.processInfo.arguments
        // The 36-row fixture's panel with 96⅓ pt offered per button, plus spacing, title and insets.
        return arguments.contains("--offline-ui") && arguments.contains("--offline-stacked-series-bounded-proposal") ? 4052 : nil
    }()

    private func childProposal(_ proposal: ProposedViewSize) -> ProposedViewSize {
        ProposedViewSize(width: proposal.width, height: fixtureHeight ?? proposal.height)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        subviews.first?.sizeThatFits(childProposal(proposal)) ?? .zero
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let offered = childProposal(proposal)
        subviews.first?.place(at: bounds.origin, anchor: .topLeading, proposal: offered)
        let incomingHeight = proposal.height.map { String(describing: $0) } ?? "ideal"
        let forwardedHeight = offered.height.map { String(describing: $0) } ?? "ideal"
        StackedEpisodeLayoutProbe.logger.notice("row=\(row, privacy: .public) part=\(part, privacy: .public) incomingHeight=\(incomingHeight, privacy: .public) offeredHeight=\(forwardedHeight, privacy: .public) placedHeight=\(bounds.height, privacy: .public)")
    }
}

extension View {
    func stackedEpisodeLayoutProbe(_ part: String) -> some View {
        modifier(StackedEpisodeLayoutProbe(part: part))
    }

    fileprivate func stackedEpisodeProposalProbe(_ part: String, fixtureHeight: CGFloat? = nil) -> some View {
        modifier(StackedEpisodeProposalProbeModifier(part: part, fixtureHeight: fixtureHeight))
    }
}

private struct StackedEpisodeProposalProbeModifier: ViewModifier {
    let part: String
    let fixtureHeight: CGFloat?
    @Environment(\.stackedEpisodeProbeRow) private var row

    func body(content: Content) -> some View {
        if StackedEpisodeLayoutProbe.enabled, let row {
            StackedEpisodeProposalProbe(row: row, part: part, fixtureHeight: fixtureHeight) { content }
        } else { content }
    }
}
#endif
#endif
