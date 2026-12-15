import SwiftUI
import NetworkMedia

struct ThirdPartyAcknowledgementsView: View {
    private let catalog = AcknowledgementCatalog.bundled
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        List {
            Section {
                Label {
                    Text(verbatim: "nastart://licenses · 应用内本地查验")
                        .fixedSize(horizontal: false, vertical: true)
                } icon: {
                    Image(systemName: "lock.fill").accessibilityHidden(true)
                }
                .font(.footnote)
                .foregroundStyle(.secondary)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("mine.licenses.local_notice")
            }.nastartListSection()

            if let catalog {
                ForEach(AcknowledgementDependency.Group.allCases) { group in
                    Section {
                        ForEach(catalog.dependencies.filter { $0.group == group }) { dependency in
                            NavigationLink {
                                AcknowledgementDetail(dependency: dependency, catalog: catalog)
                            } label: {
                                HStack(alignment: .top, spacing: 12) {
                                    NastartRowIcon(symbol: group.symbolName)
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(verbatim: dependency.name)
                                            .font(.body.weight(.medium))
                                            .fixedSize(horizontal: false, vertical: true)
                                        dependencyMetadata(dependency)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                        if dependency.resolvedOnly == true {
                                            Text("mine.licenses.resolved_only")
                                                .font(.caption2)
                                                .foregroundStyle(AppTheme.secondaryInk)
                                        }
                                    }
                                    .foregroundStyle(AppTheme.primaryInk)
                                }
                                .padding(.vertical, 4)
                            }
                            .accessibilityIdentifier("mine.licenses.dependency")
                        }
                    } header: {
                        Text(group.title)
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
        .nastartStackedPageList()
        .navigationTitle("mine.licenses.title")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                MediaNavigationActionButton(Text("tab.mine"), systemImage: "chevron.backward") {
                    dismiss()
                }
            }
        }
        .accessibilityIdentifier("mine.licenses.list")
    }

    private func dependencyMetadata(_ dependency: AcknowledgementDependency) -> some View {
        let layout = textSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 3))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 8))
        return layout {
            dependency.versionLabel
            if !textSize.isAccessibilitySize { Text("·").accessibilityHidden(true) }
            dependency.licenseLabel
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}

private struct AcknowledgementDetail: View {
    let dependency: AcknowledgementDependency
    let catalog: AcknowledgementCatalog

    private var blocks: [AcknowledgementNoticeFormatter.Block] {
        guard let raw = catalog.notice(for: dependency) else { return [] }
        return AcknowledgementNoticeFormatter.blocks(from: raw)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                summaryCard
                noticeCard
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .nastartArticleContent()
        }
        .background { NastartThemeBackground() }
        .nastartPageTheme()
        .navigationTitle(Text(verbatim: dependency.name))
        .navigationBarTitleDisplayMode(.inline)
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
                        .foregroundStyle(AppTheme.accent)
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
                        NastartRowIcon(symbol: "info.circle", color: .secondary)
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

    @ViewBuilder
    private var noticeCard: some View {
        if !blocks.isEmpty {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    NastartRowIcon(symbol: "doc.plaintext")
                    Text("mine.licenses.notice_title")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AppTheme.primaryInk)
                }

                Divider()

                VStack(alignment: .leading, spacing: 12) {
                    ForEach(Array(blocks.enumerated()), id: \.offset) { _, block in
                        switch block {
                        case .heading(let title):
                            Text(verbatim: title)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(AppTheme.primaryInk)
                                .padding(.top, 4)
                        case .copyright(let lines):
                            VStack(alignment: .leading, spacing: 3) {
                                ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                                    Text(verbatim: line)
                                        .font(.footnote.weight(.medium))
                                        .foregroundStyle(AppTheme.secondaryInk)
                                }
                            }
                            .padding(10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(AppTheme.pillFillSubtle, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        case .listItem(let marker, let body):
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                Text(verbatim: marker)
                                    .font(.callout.weight(.semibold))
                                    .foregroundStyle(AppTheme.accent)
                                    .frame(minWidth: 22, alignment: .leading)
                                Text(verbatim: body)
                                    .font(.callout)
                                    .foregroundStyle(AppTheme.primaryInk.opacity(0.92))
                                    .lineSpacing(4)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        case .paragraph(let body):
                            Text(verbatim: body)
                                .font(.callout)
                                .foregroundStyle(AppTheme.primaryInk.opacity(0.92))
                                .lineSpacing(5)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .textSelection(.enabled)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .nastartCard()
        } else {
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
                        .foregroundStyle(AppTheme.secondaryInk)
                        .lineSpacing(4)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .nastartCard()
        }
    }
}

/// Reflows 72/80-column hard-wrapped plain-text license notices into clean
/// paragraphs, headings, copyright blocks, and structured list items.
enum AcknowledgementNoticeFormatter {
    enum Block: Equatable {
        case heading(String)
        case copyright([String])
        case listItem(marker: String, body: String)
        case paragraph(String)
    }

    static func blocks(from raw: String) -> [Block] {
        let normalized = raw
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
            .replacingOccurrences(of: "\u{0C}", with: "\n\n")
            .replacingOccurrences(of: "\t", with: "    ")

        let lines = normalized.components(separatedBy: "\n")
        var rawGroups: [[String]] = []
        var current: [String] = []

        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty {
                if !current.isEmpty {
                    rawGroups.append(current)
                    current.removeAll(keepingCapacity: true)
                }
            } else if isDecorativeRule(trimmed) {
                if !current.isEmpty {
                    // Treat `Title\n=====` as a standalone heading group.
                    rawGroups.append(current)
                    current.removeAll(keepingCapacity: true)
                }
            } else {
                current.append(line)
            }
        }
        if !current.isEmpty {
            rawGroups.append(current)
        }

        var result: [Block] = []
        for group in rawGroups {
            appendFormattedBlocks(from: group, into: &result)
        }
        return result
    }

    private static func appendFormattedBlocks(from rawLines: [String], into result: inout [Block]) {
        let trimmedLines = rawLines.map { collapseInternalSpaces($0.trimmingCharacters(in: .whitespaces)) }
            .filter { !$0.isEmpty }
        guard !trimmedLines.isEmpty else { return }

        if trimmedLines.allSatisfy(isCopyrightLine) {
            result.append(.copyright(trimmedLines))
            return
        }

        // Split leading copyright lines from prose inside the same paragraph group.
        if let firstNonCopyright = trimmedLines.firstIndex(where: { !isCopyrightLine($0) }),
           firstNonCopyright > 0 {
            result.append(.copyright(Array(trimmedLines[..<firstNonCopyright])))
            appendFormattedBlocks(from: Array(rawLines[firstNonCopyright...]), into: &result)
            return
        }

        if rawLines.count <= 2,
           let first = trimmedLines.first,
           isHeadingGroup(rawLines: rawLines, trimmedLines: trimmedLines, first: first) {
            result.append(.heading(trimmedLines.joined(separator: " — ")))
            return
        }

        // Check for list items or clause sub-items inside the group.
        if let parsedItems = splitListItems(trimmedLines) {
            for item in parsedItems {
                if let marker = item.marker {
                    result.append(.listItem(marker: marker, body: item.body))
                } else {
                    result.append(.paragraph(item.body))
                }
            }
            return
        }

        result.append(.paragraph(trimmedLines.joined(separator: " ")))
    }

    private static func isDecorativeRule(_ trimmed: String) -> Bool {
        trimmed.count >= 3 && trimmed.allSatisfy { $0 == "=" || $0 == "-" || $0 == "*" || $0 == "_" }
    }

    private static func isCopyrightLine(_ line: String) -> Bool {
        let lower = line.lowercased()
        return lower.hasPrefix("copyright ") || lower.hasPrefix("copyright(") || lower.hasPrefix("(c)") || line.hasPrefix("©")
    }

    private static func isHeadingGroup(rawLines: [String], trimmedLines: [String], first: String) -> Bool {
        let joined = trimmedLines.joined(separator: " ")
        guard joined.count <= 84, !joined.hasSuffix(".") else { return false }
        let leadingSpaces = rawLines[0].prefix(while: { $0 == " " }).count
        if leadingSpaces >= 8 { return true }
        if joined == "Preamble" || joined == "Introduction" || joined == "END OF TERMS AND CONDITIONS" { return true }
        if joined.hasPrefix("APPENDIX:") || joined.hasPrefix("TERMS AND CONDITIONS") { return true }
        if trimmedLines.count == 1 && first.range(of: #"^\d+(?:\.\d+)?\.?\s+[A-Z][A-Za-z0-9 ,&/-]{2,}$"#, options: .regularExpression) != nil {
            return true
        }
        return false
    }

    private static func splitListItems(_ lines: [String]) -> [(marker: String?, body: String)]? {
        var sawMarker = false
        var chunks: [(marker: String?, lines: [String])] = []

        for line in lines {
            if let (marker, rest) = extractListMarker(line) {
                sawMarker = true
                chunks.append((marker, rest.isEmpty ? [] : [rest]))
            } else if var last = chunks.popLast() {
                last.lines.append(line)
                chunks.append(last)
            } else {
                chunks.append((nil, [line]))
            }
        }
        guard sawMarker else { return nil }
        return chunks.map { ($0.marker, $0.lines.joined(separator: " ")) }
    }

    private static func extractListMarker(_ line: String) -> (String, String)? {
        for prefix in ["- ", "* ", "• "] {
            if line.hasPrefix(prefix) {
                return ("•", String(line.dropFirst(prefix.count)).trimmingCharacters(in: .whitespaces))
            }
        }
        if let match = line.range(of: #"^(?:\([a-z0-9]{1,3}\)|[a-z0-9]{1,2}\)|\d{1,2}\.(?:\d{1,2}\.?)?)\s+"#, options: [.regularExpression, .caseInsensitive]) {
            let marker = String(line[match]).trimmingCharacters(in: .whitespaces)
            let rest = String(line[match.upperBound...]).trimmingCharacters(in: .whitespaces)
            return (marker, rest)
        }
        return nil
    }

    private static func collapseInternalSpaces(_ text: String) -> String {
        text.replacingOccurrences(of: #" {2,}"#, with: " ", options: .regularExpression)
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
