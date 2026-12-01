import SwiftUI

struct ThirdPartyAcknowledgementsView: View {
    private let catalog = AcknowledgementCatalog.bundled
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        List {
            if let catalog {
                ForEach(AcknowledgementDependency.Group.allCases) { group in
                    Section {
                        ForEach(catalog.dependencies.filter { $0.group == group }) { dependency in
                            NavigationLink {
                                AcknowledgementDetail(dependency: dependency, catalog: catalog)
                            } label: {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(verbatim: dependency.name).font(AppTheme.rowTitleFont.weight(.medium))
                                    dependency.versionLabel
                                    dependency.licenseLabel
                                    if dependency.resolvedOnly == true {
                                        Text("mine.licenses.resolved_only").font(.footnote).foregroundStyle(AppTheme.secondaryInk)
                                    }
                                }
                                .foregroundStyle(AppTheme.primaryInk)
                                .padding(.vertical, 6)
                            }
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
        .listStyle(.insetGrouped)
        .nastartReadableWidth()
        .nastartPageTheme()
        .navigationTitle("mine.licenses.title")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button {
                    dismiss()
                } label: {
                    Label("tab.mine", systemImage: "arrowtriangle.left.fill")
                        .font(.caption.weight(.semibold))
                }
                .buttonStyle(NastartPillButtonStyle(size: .small, tone: .tonal))
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "lock.fill")
                    .font(.caption2)
                Text(verbatim: "nastart://licenses · 应用内本地查验")
                    .font(.caption)
                Spacer()
            }
            .foregroundStyle(AppTheme.secondaryInk)
            .padding(.horizontal, 18)
            .frame(height: 38)
            .background(AppTheme.secondarySurface.opacity(0.95))
            .overlay(alignment: .top) {
                Rectangle().fill(AppTheme.hairline).frame(height: 0.5)
            }
        }
        .accessibilityIdentifier("mine.licenses.list")
    }
}

private struct AcknowledgementDetail: View {
    let dependency: AcknowledgementDependency
    let catalog: AcknowledgementCatalog

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                dependency.versionLabel
                dependency.licenseLabel
                if dependency.resolvedOnly == true {
                    Text("mine.licenses.resolved_only").font(.footnote).foregroundStyle(.secondary)
                }
                if let text = catalog.notice(for: dependency) {
                    Text(verbatim: text).font(.callout)
                } else if dependency.firstParty != true {
                    Text("mine.licenses.notice_unavailable").font(.callout)
                }
            }
            .textSelection(.enabled)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
        }
        .background { NastartThemeBackground() }
        .nastartReadableWidth().nastartPageTheme()
        .navigationTitle(Text(verbatim: dependency.name))
        .navigationBarTitleDisplayMode(.inline)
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
