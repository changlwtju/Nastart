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
    private static let showConfigCommand = "docker exec nastart-agent nastart-agent show-config 2>/dev/null || nastart-agent show-config"
    private static let spkURL = URL(string: "https://nastart.lagransun.cn/nastart-agent.spk")!

    @State private var brand: AgentInstallBrand
    @State private var copied = false
    @State private var copiedShowConfig = false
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
        VStack(alignment: .leading, spacing: 18) {
            Text("agent.install.title")
                .font(AppTheme.heroSerifFont)
                .foregroundStyle(AppTheme.primaryInk)
                .accessibilityAddTraits(.isHeader)

            Button {
                showBrandPicker.toggle()
            } label: {
                HStack {
                    Text("agent.install.brand")
                        .foregroundStyle(AppTheme.secondaryInk)
                    Spacer()
                    Text(brand.label)
                        .fontWeight(.semibold)
                        .foregroundStyle(AppTheme.primaryInk)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.caption)
                        .foregroundStyle(AppTheme.secondaryInk)
                }
                .padding(.horizontal, 16)
                .frame(minHeight: AppTheme.settingsRowMinHeight)
                .background(AppTheme.secondarySurface, in: RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius, style: .continuous)
                        .stroke(AppTheme.hairline, lineWidth: 1)
                }
            }
            .buttonStyle(.plain)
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
                                    .foregroundStyle(AppTheme.primaryInk)
                                Spacer()
                                if brand == option {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(AppTheme.accent)
                                }
                            }
                            .padding(.horizontal, 16)
                            .frame(height: 44)
                            .background(
                                brand == option ? AppTheme.selectedRowFill : AppTheme.secondarySurface,
                                in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                            )
                        }
                        .buttonStyle(.plain)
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
                    .buttonStyle(NastartPillButtonStyle(size: .small, tone: .tonal))
                    .accessibilityAddTraits(.isLink)
                }
                step(2, title: "agent.install.spk.apply", detail: "agent.install.spk.apply.detail") {}
                step(3, title: "agent.install.spk.check", detail: "agent.install.spk.check.detail") {}
            } else {
                step(1, title: "agent.install.ssh.title", detail: brand.sshStep) {}
                step(2, title: "agent.install.command.title", detail: "agent.install.command.detail") {
                    Text(verbatim: Self.command)
                        .font(.system(.footnote, design: .monospaced))
                        .foregroundStyle(AppTheme.primaryInk)
                        .textSelection(.enabled)
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(AppTheme.pillFillSubtle, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    Button(copied ? "agent.install.command.copied" : "agent.install.command.copy") {
                        copyCommand(Self.command)
                        copied = true
                    }
                    .buttonStyle(NastartPillButtonStyle(size: .small, tone: .tonal))
                }
                step(3, title: "agent.install.result.title", detail: "agent.install.result.detail") {}
            }

            // Explicit Step 4 answering "where do pairing code and QR come from" without hunting logs.
            step(4, title: "获取 6 位配对码与二维码", detail: "无需去容器分页日志中翻找；在 NAS 终端执行下方命令（或打开群晖套件主页），即可直接同时查看 6 位配对码与扫描二维码。") {
                Text(verbatim: Self.showConfigCommand)
                    .font(.system(.footnote, design: .monospaced))
                    .foregroundStyle(AppTheme.primaryInk)
                    .textSelection(.enabled)
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(AppTheme.pillFillSubtle, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                Button(copiedShowConfig ? "已复制查码命令" : "复制查码命令") {
                    copyCommand(Self.showConfigCommand)
                    copiedShowConfig = true
                }
                .buttonStyle(NastartPillButtonStyle(size: .small, tone: .tonal))
            }

            Button(action: onInstalled) {
                Label("agent.install.done", systemImage: "link")
            }
            .buttonStyle(NastartPillButtonStyle(size: .medium, tone: .inverted, expandsHorizontally: true))
        }
        .frame(maxWidth: 580)
        .padding(20)
        .frame(maxWidth: .infinity)
    }

    private func step<Content: View>(_ number: Int, title: LocalizedStringKey, detail: LocalizedStringKey,
                                     @ViewBuilder content: () -> Content) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(number.formatted())
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(AppTheme.accent)
                .frame(width: 26, height: 26)
                .background(AppTheme.softAccent, in: Circle())
            VStack(alignment: .leading, spacing: 8) {
                Text(title)
                    .font(.headline)
                    .foregroundStyle(AppTheme.primaryInk)
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(AppTheme.secondaryInk)
                content()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(AppTheme.secondarySurface, in: RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius, style: .continuous)
                .stroke(AppTheme.hairline, lineWidth: 1)
        }
    }
}
