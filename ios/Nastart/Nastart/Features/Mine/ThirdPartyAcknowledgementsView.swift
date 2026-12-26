import SwiftUI
import UIKit

struct ThirdPartyAcknowledgementsView: View {
    private let catalog = AcknowledgementCatalog.bundled
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        List {
            if let catalog {
                let primaryDependencies = catalog.dependencies.filter { $0.resolvedOnly != true }
                let transitiveDependencies = catalog.dependencies.filter { $0.resolvedOnly == true }

                ForEach(AcknowledgementDependency.Group.allCases) { group in
                    let items = primaryDependencies.filter { $0.group == group }
                    if !items.isEmpty {
                        groupSection(for: group, items: items, in: catalog)
                    }
                }

                if !transitiveDependencies.isEmpty {
                    Section {
                        NavigationLink {
                            TransitiveAcknowledgementsView(dependencies: transitiveDependencies, catalog: catalog)
                        } label: {
                            HStack(spacing: 12) {
                                NastartRowIcon(symbol: "shippingbox")
                                Text("其他传递依赖")
                                    .font(.body.weight(.medium))
                                    .foregroundStyle(AppTheme.primaryInk)
                                Spacer(minLength: 8)
                                Text("\(transitiveDependencies.count) 项")
                                    .font(.subheadline)
                                    .foregroundStyle(DeviceInformationStyle.note)
                            }
                            .padding(.vertical, 2)
                        }
                        .accessibilityIdentifier("mine.licenses.transitive")
                    } header: {
                        NastartSectionHeader40(title: "更多依赖")
                    }.nastartListSection()
                }
            } else {
                Section {
                    NastartEmptyStateCard(
                        symbol: "doc.text",
                        title: "mine.licenses.unavailable",
                        message: "未能加载随包开源许可清单"
                    )
                }.nastartListSection()
            }
        }
        .nastartInlineStackedPageList()
        .navigationTitle("mine.licenses.title")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .accessibilityIdentifier("mine.licenses.list")
    }

    private func groupSection(for group: AcknowledgementDependency.Group, items: [AcknowledgementDependency], in catalog: AcknowledgementCatalog) -> some View {
        Section {
            ForEach(items) { dependency in
                dependencyRow(for: dependency, group: group, in: catalog)
            }
        } header: {
            NastartSectionHeader40(title: group.title)
        }.nastartListSection()
    }

    private func dependencyRow(for dependency: AcknowledgementDependency, group: AcknowledgementDependency.Group, in catalog: AcknowledgementCatalog) -> some View {
        NavigationLink {
            AcknowledgementDetail(dependency: dependency, catalog: catalog)
        } label: {
            HStack(alignment: .center, spacing: 12) {
                NastartRowIcon(symbol: group.symbolName)
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: dependency.name)
                        .font(.body.weight(.medium))
                        .foregroundStyle(AppTheme.primaryInk)
                        .fixedSize(horizontal: false, vertical: true)
                    if textSize.isAccessibilitySize {
                        dependency.licenseLabel
                            .font(.caption)
                            .foregroundStyle(DeviceInformationStyle.note)
                    }
                }
                if !textSize.isAccessibilitySize {
                    Spacer(minLength: 8)
                    dependency.licenseLabel
                        .font(.caption)
                        .foregroundStyle(DeviceInformationStyle.note)
                        .lineLimit(1)
                }
            }
            .padding(.vertical, 2)
        }
        .accessibilityIdentifier("mine.licenses.dependency")
    }
}

private struct TransitiveAcknowledgementsView: View {
    let dependencies: [AcknowledgementDependency]
    let catalog: AcknowledgementCatalog

    var body: some View {
        List {
            Section {
                ForEach(dependencies) { dependency in
                    NavigationLink {
                        AcknowledgementDetail(dependency: dependency, catalog: catalog)
                    } label: {
                        HStack(spacing: 12) {
                            NastartRowIcon(symbol: dependency.group.symbolName)
                            Text(verbatim: dependency.name)
                                .font(.body.weight(.medium))
                                .foregroundStyle(AppTheme.primaryInk)
                            Spacer(minLength: 8)
                            dependency.licenseLabel
                                .font(.caption)
                                .foregroundStyle(DeviceInformationStyle.note)
                                .lineLimit(1)
                        }
                        .padding(.vertical, 2)
                    }
                }
            } footer: {
                Text("以下为构建时随主依赖自动引入的开源组件，点击可查看完整许可声明。")
                    .foregroundStyle(DeviceInformationStyle.note)
            }.nastartListSection()
        }
        .nastartInlineStackedPageList()
        .navigationTitle("其他传递依赖")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct AcknowledgementDetail: View {
    let dependency: AcknowledgementDependency
    private let notice: String?
    private let paragraphs: [String]

    init(dependency: AcknowledgementDependency, catalog: AcknowledgementCatalog) {
        self.dependency = dependency
        let notice = catalog.notice(for: dependency)
        self.notice = notice
        paragraphs = notice.map(AcknowledgementNoticeFormatter.paragraphs) ?? []
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                summaryCard
                    .padding(.bottom, 16)
                if paragraphs.isEmpty {
                    unavailableNotice
                } else {
                    noticeHeading
                    ForEach(paragraphs.indices, id: \.self) { index in
                        Text(verbatim: paragraphs[index].trimmingCharacters(in: .newlines))
                            .font(.callout)
                            .foregroundStyle(AppTheme.primaryInk)
                            .lineSpacing(4)
                            .textSelection(.enabled)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("mine.licenses.notice.paragraph.\(index)")
                            .padding(.bottom, 12)
                            .modifier(LicenseNoticeRow())
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .nastartArticleContent()
        }
        .nastartPageTheme(continuousCanvas: true)
        .navigationTitle(Text(verbatim: dependency.name))
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("mine.licenses.detail")
    }

    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center, spacing: 12) {
                NastartIconBadge(symbol: dependency.group.symbolName, side: 40, iconSize: 18, cornerRadius: 12)
                VStack(alignment: .leading, spacing: 4) {
                    Text(verbatim: dependency.name)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(AppTheme.primaryInk)
                    Text(dependency.group.title)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(AppTheme.accentText)
                }
                Spacer(minLength: 0)
            }

            Divider()

            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 12) {
                    NastartRowIcon(symbol: "tag")
                    dependency.versionLabel
                        .font(.subheadline)
                        .foregroundStyle(AppTheme.primaryInk)
                }
                HStack(spacing: 12) {
                    NastartRowIcon(symbol: "checkmark.seal")
                    dependency.licenseLabel
                        .font(.subheadline)
                        .foregroundStyle(AppTheme.primaryInk)
                }
                if dependency.resolvedOnly == true {
                    HStack(spacing: 12) {
                        NastartRowIcon(symbol: "info.circle")
                        Text("mine.licenses.resolved_only")
                            .font(.footnote)
                            .foregroundStyle(AppTheme.secondaryInk)
                    }
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .nastartCard()
    }

    private var noticeHeading: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("mine.licenses.notice_title", systemImage: "doc.plaintext")
                .font(.subheadline.weight(.semibold))
                .accessibilityAddTraits(.isHeader)
            if let notice {
                Button {
                    UIPasteboard.general.string = notice
                } label: {
                    Label("mine.licenses.copy_notice", systemImage: "doc.on.doc")
                        .font(.subheadline)
                        .foregroundStyle(AppTheme.accentText)
                }
                .buttonStyle(.borderless)
                .accessibilityIdentifier("mine.licenses.copy_notice")
            }
            Divider()
        }
        .padding(.vertical, 16)
        .modifier(LicenseNoticeRow())
    }

    private var unavailableNotice: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                NastartRowIcon(symbol: dependency.firstParty == true ? "checkmark.seal" : "doc.text")
                Text(dependency.firstParty == true ? "mine.licenses.first_party" : "mine.licenses.notice_unavailable")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(AppTheme.primaryInk)
            }
            if dependency.firstParty == true {
                Text("mine.licenses.first_party_summary")
                    .font(.callout)
                    .foregroundStyle(DeviceInformationStyle.note)
                    .lineSpacing(4)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .nastartCard()
    }
}

private struct LicenseNoticeRow: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .nastartSurface()
    }
}

enum AcknowledgementNoticeFormatter {
    static let maximumParagraphLength = 768

    /// Split on blank lines, and bound even a notice with no paragraph breaks.
    /// Joining the slices restores the exact bundled text, including its line endings.
    static func paragraphs(from notice: String) -> [String] {
        var result: [String] = []
        var start = notice.startIndex
        var end = start
        var lastWhitespace: String.Index?
        var length = 0
        var lineHasText = false

        while end < notice.endIndex {
            let character = notice[end]
            notice.formIndex(after: &end)
            length += 1
            if character.isWhitespace { lastWhitespace = end }
            let endsParagraph = character.isNewline && !lineHasText && length > 1
            if endsParagraph || length == maximumParagraphLength {
                let boundary = endsParagraph ? end : (lastWhitespace ?? end)
                result.append(String(notice[start..<boundary]))
                start = boundary
                end = boundary
                lastWhitespace = nil
                length = 0
            }
            if character.isNewline { lineHasText = false }
            else if !character.isWhitespace { lineHasText = true }
        }
        if start < notice.endIndex { result.append(String(notice[start...])) }
        return result
    }
}

private struct AcknowledgementDependency: Decodable, Identifiable {
    enum Group: String, Decodable, CaseIterable, Identifiable {
        case swiftPackages, cocoaPods, nativeComponents

        var id: Self { self }

        var title: LocalizedStringKey {
            switch self {
            case .swiftPackages: return "mine.licenses.swift_packages"
            case .cocoaPods: return "mine.licenses.cocoapods"
            case .nativeComponents: return "mine.licenses.native_components"
            }
        }

        var symbolName: String {
            switch self {
            case .swiftPackages: return "shippingbox"
            case .cocoaPods: return "puzzlepiece.extension"
            case .nativeComponents: return "cpu"
            }
        }
    }

    let name: String
    let group: Group
    let version: String?
    let license: String?
    let notice: String?
    let firstParty: Bool?
    let resolvedOnly: Bool?

    var id: String { name }

    var versionLabel: Text {
        if let version { return Text("mine.licenses.version \(version)") }
        return Text("mine.licenses.version_unverified")
    }

    var licenseLabel: Text {
        if firstParty == true { return Text("mine.licenses.first_party") }
        if let license { return Text("mine.licenses.license \(license)") }
        return Text("mine.licenses.license_unverified")
    }
}

private struct AcknowledgementCatalog {
    private struct PodAcknowledgements: Decodable {
        struct Specifier: Decodable {
            let Title: String?
            let FooterText: String?
        }
        let PreferenceSpecifiers: [Specifier]
    }

    private static let directory = "ThirdPartyAcknowledgements"
    let dependencies: [AcknowledgementDependency]
    private let podAcknowledgements: [PodAcknowledgements.Specifier]

    static let bundled: Self? = {
        guard let url = Bundle.main.url(forResource: "Dependencies", withExtension: "json", subdirectory: directory),
              let data = try? Data(contentsOf: url),
              let dependencies = try? JSONDecoder().decode([AcknowledgementDependency].self, from: data) else { return nil }

        var specs: [PodAcknowledgements.Specifier] = []
        if let url = Bundle.main.url(forResource: "Pods-Nastart-acknowledgements", withExtension: "plist"),
           let data = try? Data(contentsOf: url),
           let pods = try? PropertyListDecoder().decode(PodAcknowledgements.self, from: data) {
            specs = pods.PreferenceSpecifiers
        }
        return Self(dependencies: dependencies, podAcknowledgements: specs)
    }()

    func notice(for dependency: AcknowledgementDependency) -> String? {
        if dependency.group == .cocoaPods {
            return podAcknowledgements.first { $0.Title == dependency.name }?.FooterText
        }
        guard let file = dependency.notice,
              let url = Bundle.main.url(forResource: file, withExtension: "txt",
                                        subdirectory: Self.directory + "/Notices") else { return nil }
        return try? String(contentsOf: url, encoding: .utf8)
    }
}
