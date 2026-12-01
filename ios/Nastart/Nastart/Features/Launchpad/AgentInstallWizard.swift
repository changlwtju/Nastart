import SwiftUI

enum AgentInstallBrand: String, CaseIterable, Identifiable {
    case synology, qnap, truenas, unraid, linux

    var id: Self { self }
    var label: LocalizedStringKey {
        switch self {
        case .synology: "agent.install.brand.synology"
        case .qnap: "QNAP"
        case .truenas: "TrueNAS"
        case .unraid: "Unraid"
        case .linux: "agent.install.brand.linux"
        }
    }

    var sshStep: LocalizedStringKey { LocalizedStringKey("agent.install." + rawValue + ".ssh") }
}

struct AgentInstallWizard: View {
    private static let command = "curl -fsSL --proto '=https' --proto-redir '=https' https://nastart.lagransun.cn/install.sh -o install-agent.sh && sh install-agent.sh"
    private static let spkURL = URL(string: "https://nastart.lagransun.cn/nastart-agent.spk")!

    @State private var brand: AgentInstallBrand
    @State private var copied = false
    @State private var showBrandPicker = false
    @Environment(\.openURL) private var openURL
    let copyCommand: (String) -> Void
    let onInstalled: () -> Void

    init(brand: AgentInstallBrand, copyCommand: @escaping (String) -> Void, onInstalled: @escaping () -> Void) {
        _brand = State(initialValue: brand)
        self.copyCommand = copyCommand
        self.onInstalled = onInstalled
    }

    var body: some View {
        ScrollView { content }
    }

    var content: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("agent.install.title").font(.title2.weight(.bold))
                .accessibilityAddTraits(.isHeader)

            Button {
                showBrandPicker.toggle()
            } label: {
                HStack {
                    Text("agent.install.brand")
                    Spacer()
                    Text(brand.label)
                    Image(systemName: "chevron.up.chevron.down").font(.caption)
                }
            }
            .buttonStyle(.bordered)
            if showBrandPicker {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(AgentInstallBrand.allCases) { option in
                        Button {
                            brand = option
                            copied = false
                            showBrandPicker = false
                        } label: {
                            HStack {
                                Text(option.label)
                                Spacer()
                                if brand == option { Image(systemName: "checkmark") }
                            }
                        }
                        .buttonStyle(.bordered)
                    }
                }
            }

            if brand == .synology {
                step(1, title: "agent.install.spk.download", detail: "agent.install.spk.download.detail") {
                    Button {
                        openURL(Self.spkURL)
                    } label: {
                        Label("agent.install.spk.link", systemImage: "arrow.down.circle")
                    }
                    .buttonStyle(.bordered)
                    .accessibilityAddTraits(.isLink)
                }
                step(2, title: "agent.install.spk.apply", detail: "agent.install.spk.apply.detail") {}
                step(3, title: "agent.install.spk.check", detail: "agent.install.spk.check.detail") {}
            } else {
                step(1, title: "agent.install.ssh.title", detail: brand.sshStep) {}
                step(2, title: "agent.install.command.title", detail: "agent.install.command.detail") {
                    Text(verbatim: Self.command)
                        .font(.system(.footnote, design: .monospaced))
                        .textSelection(.enabled)
                    Button(copied ? "agent.install.command.copied" : "agent.install.command.copy") {
                        copyCommand(Self.command)
                        copied = true
                    }
                }
                step(3, title: "agent.install.result.title", detail: "agent.install.result.detail") {}
            }

            Button(action: onInstalled) {
                Label("agent.install.done", systemImage: "link")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
        }
        .frame(maxWidth: 560)
        .padding(20)
        .frame(maxWidth: .infinity)
    }

    private func step<Content: View>(_ number: Int, title: LocalizedStringKey, detail: LocalizedStringKey,
                                     @ViewBuilder content: () -> Content) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(number.formatted()).font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.accentColor)
                .padding(.top, 2)
            VStack(alignment: .leading, spacing: 6) {
                Text(title).font(.headline)
                Text(detail).font(.subheadline).foregroundStyle(.secondary)
                content()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))
    }
}
