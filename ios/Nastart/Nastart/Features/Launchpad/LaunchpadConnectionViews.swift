import SwiftUI
import NetworkMedia
import UIKit

/// A saved connection being restored is not a first-time NAS setup.
struct NASConnectionRecoveryView: View {
    let state: NASConnectionRecoveryState
    var compact = false
    var rejection: DSMClientError? = nil
    var cachedAt: Date? = nil
    let retry: () -> Void
    let settings: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if state == .restoring {
                ProgressView("connect.restore.title")
                    .tint(AppTheme.accent)
            } else {
                Label(rejection == nil ? "connect.restore.failed" : "connect.restore.rejected",
                      systemImage: rejection == nil ? "wifi.exclamationmark" : "person.crop.circle.badge.exclamationmark")
                    .font(.headline)
            }
            Group {
                if let message = rejection?.errorDescription {
                    Text(message)
                } else {
                    Text(LocalizedStringKey(state == .restoring ? "connect.restore.detail" : "connect.restore.failed_detail"))
                }
            }
                .font(.subheadline)
                .foregroundStyle(DeviceInformationStyle.note)
                .fixedSize(horizontal: false, vertical: true)
            if let cachedAt {
                Text(LaunchpadCachedTime.text(cachedAt))
                    .font(.caption)
                    .foregroundStyle(DeviceInformationStyle.note)
                    .accessibilityIdentifier("nas.connection.cachedAt")
            }
            if state == .failed {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 24) {
                        recoveryButtons
                    }
                    VStack(alignment: .leading, spacing: 10) {
                        recoveryButtons
                    }
                }
            }
        }
        .padding(compact ? 16 : 24)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background { NastartThemeBackground() }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("nas.connection.recovery")
    }

    @ViewBuilder private var recoveryButtons: some View {
        if rejection?.allowsRetryWithSameCredential ?? true {
            Button("connect.status.retry", action: retry)
                .accessibilityIdentifier("nas.connection.retry")
        }
        Button("connect.restore.settings", action: settings)
            .accessibilityIdentifier("nas.connection.settings")
    }
}

enum LaunchpadCachedTime {
    static func text(_ date: Date) -> String {
        String(format: NSLocalizedString("data.refresh.cached_at", comment: ""),
               date.formatted(date: .abbreviated, time: .shortened))
    }
}

enum DSMCertificateTrustPolicy {
    /// A private HTTPS address is trusted automatically, and that trust is saved with the
    /// connection. It is not the user's choice, so it must not carry over to a public address
    /// typed into this form. A public address keeps its saved value, with a visible warning.
    static func initialToggle(savedTrust: Bool, savedAddress: String) -> Bool {
        guard savedTrust, let host = URL(string: savedAddress)?.host else { return false }
        return !NetworkHostClassifier.isPrivate(host)
    }
}

struct NASConnectionWelcomeView: View {
    let addNASAction: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                Image(systemName: "server.rack")
                    .font(.system(size: 30, weight: .medium))
                    .foregroundStyle(AppTheme.invertedForeground)
                    .frame(width: 52, height: 52)
                    .background(AppTheme.invertedBackground)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 8) {
                    Text("connect.welcome.title")
                        .font(.title2.weight(.semibold))
                        .accessibilityAddTraits(.isHeader)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("connect.welcome.subtitle")
                        .font(.body)
                        .foregroundStyle(DeviceInformationStyle.note)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Button(action: addNASAction) {
                    Label("connect.welcome.action", systemImage: "plus")
                }
                .buttonStyle(NastartPrimaryButtonStyle())
                .accessibilityIdentifier("connect.welcome.addNAS")

                Label("connect.welcome.security", systemImage: "lock.shield")
                    .font(.footnote)
                    .foregroundStyle(DeviceInformationStyle.note)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: 460, alignment: .leading)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 24)
            .padding(.vertical, 34)
        }
        .background { NastartThemeBackground() }
    }
}

struct ManualServiceEditorView: View {
    @EnvironmentObject private var dataStore: AppDataStore
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var address = ""
    @State private var category: ServiceCategory = .tools
    @State private var showsValidationError = false

    init(initialName: String = "", initialCategory: ServiceCategory = .tools) {
        _name = State(initialValue: initialName)
        _category = State(initialValue: initialCategory)
    }

    var body: some View {
        Form {
            Section {
                Text("manual.service.intro")
                    .font(.subheadline)
                    .foregroundStyle(DeviceInformationStyle.note)
                    .fixedSize(horizontal: false, vertical: true)
            }.nastartListSection()

            Section {
                TextField("manual.service.name.placeholder", text: $name)
                    .textInputAutocapitalization(.words)
                    .autocorrectionDisabled()
                TextField("manual.service.url.placeholder", text: $address)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.URL)
                Picker("manual.service.category", selection: $category) {
                    ForEach(ServiceCategory.defaultOrder.filter { $0 != .favorites }) { category in
                        Label(LocalizedStringKey(category.titleKey), systemImage: category.symbolName)
                            .tag(category)
                    }
                }
            } footer: {
                Text("manual.service.footer")
            }.nastartListSection()
        }
        .nastartStackedPageList()
        .navigationTitle("manual.service.add")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                MediaNavigationActionButton(Text("action.cancel")) {
                    dismiss()
                }
            }
            ToolbarItem(placement: .navigationBarTrailing) {
                MediaNavigationActionButton(Text("action.save"), systemImage: "checkmark") {
                    guard let endpoint = normalizedURL, !normalizedName.isEmpty else {
                        showsValidationError = true
                        return
                    }
                    dataStore.addManualService(
                        name: normalizedName,
                        endpoint: endpoint,
                        category: category,
                        iconText: ""
                    )
                    dismiss()
                }
            }
        }
        .alert("manual.service.invalid", isPresented: $showsValidationError) {
            Button("action.ok", role: .cancel) {}
        }
    }

    private var normalizedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var normalizedURL: URL? {
        UserConfiguredServiceURLPolicy.normalizedURL(from: address)
    }
}

private enum DSMConnectionProtocol: String, CaseIterable, Identifiable {
    case http
    case https

    var id: String { rawValue }
    var title: String { rawValue.uppercased() }
}

private enum DSMConnectionInputError: LocalizedError {
    case remoteLocalOnlyHost
}

private enum DSMConnectionLocation: String, CaseIterable, Identifiable {
    case local
    case remote

    var id: String { rawValue }

    var titleKey: String {
        switch self {
        case .local: return "connect.location.local"
        case .remote: return "connect.location.remote"
        }
    }

    var hostPlaceholderKey: String {
        switch self {
        case .local: return "connect.host.example.local"
        case .remote: return "connect.host.example.remote"
        }
    }

    var hostHintKey: String {
        switch self {
        case .local: return "connect.host.hint.local"
        case .remote: return "connect.host.hint.remote"
        }
    }
}

struct DSMRememberedLoginDraft {
    private(set) var rememberNAS: Bool
    private(set) var rememberAccount: Bool
    private var savesPassword: Bool

    init(rememberNAS: Bool = true, rememberAccount: Bool = true, rememberPassword: Bool = true) {
        self.rememberNAS = rememberNAS
        self.rememberAccount = rememberAccount
        savesPassword = rememberPassword && rememberNAS && rememberAccount
    }

    var rememberFilledDetails: Bool {
        get { rememberNAS && rememberAccount }
        set {
            rememberNAS = newValue
            rememberAccount = newValue
            if !newValue { savesPassword = false }
        }
    }

    var rememberPassword: Bool {
        get { savesPassword }
        set { savesPassword = newValue && rememberFilledDetails }
    }

    // Commit after authentication. Preferences describe the new login only
    // once its Keychain operation succeeds.
    func commit(
        credential: StoredNASCredential,
        saveCredential: (StoredNASCredential) throws -> Void,
        removeCredential: () throws -> Void,
        savePreferences: () -> Void
    ) throws {
        try Task.checkCancellation()
        if rememberPassword {
            try saveCredential(credential)
        } else {
            try removeCredential()
        }
        savePreferences()
    }
}

struct DSMConnectionFlowView: View {
    var isRecovery = false
    var showsCancelButton = true
    let onConnected: () -> Void
    @EnvironmentObject private var dataStore: AppDataStore
    @EnvironmentObject private var connectionStore: NASConnectionStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @AppStorage("connect.remember.nas") private var savedRememberNAS = true
    @AppStorage("connect.remember.account") private var savedRememberAccount = true
    @AppStorage("connect.remember.password") private var savedRememberPassword = true
    @AppStorage("connect.remembered.host") private var rememberedHost = ""
    @AppStorage("connect.remembered.account") private var rememberedAccount = ""
    @AppStorage("connect.remembered.location") private var rememberedLocationRaw = DSMConnectionLocation.remote.rawValue
    @AppStorage("connect.remembered.protocol") private var rememberedProtocolRaw = DSMConnectionProtocol.https.rawValue
    @AppStorage("connect.remembered.self_signed") private var rememberedAllowsSelfSignedCertificates = false
    @AppStorage("connect.remembered.fixed_address") private var rememberedUsesOnlyConfiguredAddress = false
    @State private var rememberedLogin = DSMRememberedLoginDraft()
    @State private var host = ""
    @State private var account = ""
    @State private var password = ""
    @State private var oneTimeCode = ""
    @State private var accessLocation: DSMConnectionLocation = .remote
    @State private var connectionProtocol: DSMConnectionProtocol = .https
    @State private var port = "443"
    @State private var portWasEdited = false
    @State private var basePath = ""
    @State private var allowsSelfSignedCertificates = false
    @State private var usesOnlyConfiguredAddress = false
    @State private var showsPassword = false
    @State private var isConnecting = false
    @State private var connectionStatusKey = "connect.review.authenticating"
    @State private var errorMessage = ""
    @State private var connectionTask: Task<Void, Never>?
    @State private var connectionAttemptID: UUID?
    @State private var didLoadRememberedLogin = false
    @State private var showsAdvancedOptions = false
    @State private var hasEditedHost = false
    @State private var hasEditedPort = false
    @FocusState private var focusedField: ConnectionField?

    private enum ConnectionField: Hashable {
        case host, port, account, password, basePath, oneTimeCode
    }

    var body: some View {
        List {

            Section {
                NavigationLink {
                    LANDiscoveryView(selectedHost: $host)
                } label: {
                    Label("connect.scan.title", systemImage: "dot.radiowaves.left.and.right")
                }
                .accessibilityIdentifier("connect.lan.discovery")
            } header: {
                Text("connect.section.quick_import")
            } footer: {
                Text("connect.quick_import.hint")
            }.nastartListSection()

            Section {
                VStack(alignment: .leading, spacing: 8) {
                    Text("connect.location")
                        .font(.subheadline)
                        .foregroundStyle(DeviceInformationStyle.note)
                    Picker("connect.location", selection: $accessLocation) {
                        ForEach(DSMConnectionLocation.allCases) { location in
                            Text(LocalizedStringKey(location.titleKey)).tag(location)
                        }
                    }
                    .pickerStyle(.segmented)
                    .accessibilityLabel(Text("connect.location"))
                    .accessibilityIdentifier("connect.accessLocation")
                }
                .onChange(of: accessLocation) { location in
                    if location == .remote {
                        connectionProtocol = .https
                        allowsSelfSignedCertificates = false
                    }
                    refreshDefaultPortIfNeeded()
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("connect.protocol")
                        .font(.subheadline)
                        .foregroundStyle(DeviceInformationStyle.note)
                    Picker("connect.protocol", selection: $connectionProtocol) {
                        ForEach(DSMConnectionProtocol.allCases) { item in
                            Text(item.title).tag(item)
                        }
                    }
                    .pickerStyle(.segmented)
                    .disabled(accessLocation == .remote)
                }
                .onChange(of: connectionProtocol) { item in
                    if item == .http {
                        allowsSelfSignedCertificates = false
                    }
                    refreshDefaultPortIfNeeded()
                }

                formTextField(
                    titleKey: "connect.host",
                    placeholderKey: "connect.input.host",
                    text: $host,
                    keyboardType: .URL,
                    identifier: "connect.field.host",
                    field: .host,
                    submitLabel: .next,
                    onSubmit: { focusedField = .account }
                )
                .onChange(of: host) { value in
                    if !value.isEmpty { hasEditedHost = true }
                    adoptAddressInput(from: value)
                }

                if let hostValidationKey {
                    fieldValidationMessage(hostValidationKey, identifier: "connect.validation.host")
                }

                formTextField(
                    titleKey: "connect.port",
                    placeholderKey: "connect.port.example",
                    text: Binding(
                        get: { port },
                        set: { value in
                            port = value
                            portWasEdited = true
                            hasEditedPort = true
                        }
                    ),
                    keyboardType: .numberPad,
                    field: .port,
                    submitLabel: .next,
                    onSubmit: { focusedField = .account }
                )

                if let portValidationKey {
                    fieldValidationMessage(portValidationKey, identifier: "connect.validation.port")
                }

                if !host.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    LabeledContent("connect.preview.address") {
                        Text(composedAddress)
                            .font(.footnote.monospaced())
                            .foregroundStyle(DeviceInformationStyle.note)
                            .multilineTextAlignment(.trailing)
                            .textSelection(.enabled)
                    }
                    .accessibilityIdentifier("connect.preview.address")
                }
            } header: {
                Text("connect.section.target")
            } footer: {
                Text("connect.input.address_hint")
            }.nastartListSection()

            Section {
                formTextField(
                    titleKey: "connect.account",
                    placeholderKey: "connect.input.account",
                    text: $account,
                    keyboardType: .asciiCapable,
                    identifier: "connect.field.account",
                    field: .account,
                    submitLabel: .next,
                    onSubmit: { focusedField = .password }
                )
                .textContentType(.username)

                if dynamicTypeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("connect.password")
                            .foregroundStyle(.primary)
                        HStack(spacing: 12) {
                            passwordInputField
                            passwordToggleButton
                        }
                    }
                    .padding(.vertical, 2)
                } else {
                    HStack(spacing: 12) {
                        Text("connect.password")
                            .frame(minWidth: 76, alignment: .leading)
                            .foregroundStyle(.primary)
                        passwordInputField
                        passwordToggleButton
                    }
                }
            } header: {
                Text("connect.section.account")
            }.nastartListSection()

            Section {
                Button {
                    withAnimation(.easeInOut(duration: 0.18)) {
                        showsAdvancedOptions.toggle()
                    }
                } label: {
                    HStack(spacing: 10) {
                        Text("connect.section.advanced")
                            .foregroundStyle(.primary)
                        Spacer()
                        Image(systemName: showsAdvancedOptions ? "chevron.up" : "chevron.down")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("connect.section.advanced.toggle")

                if !showsAdvancedOptions && allowsSelfSignedCertificates {
                    Text(accessLocation == .remote
                         ? "connect.trust_self_signed.public_warning"
                         : "connect.trust_self_signed.inline_hint")
                        .font(.caption)
                        .foregroundStyle(accessLocation == .remote ? AppTheme.accentDeep : DeviceInformationStyle.note)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("connect.security.collapsed_notice")
                }

                if showsAdvancedOptions {
                    formTextField(
                        titleKey: "connect.path",
                        placeholderKey: "connect.input.path",
                        text: $basePath,
                        keyboardType: .URL,
                        field: .basePath,
                        submitLabel: .next,
                        onSubmit: { focusedField = .oneTimeCode }
                    )

                    formTextField(
                        titleKey: "connect.input.otp_label",
                        placeholderKey: "connect.input.otp",
                        text: $oneTimeCode,
                        keyboardType: .numberPad,
                        field: .oneTimeCode,
                        submitLabel: .done,
                        onSubmit: { focusedField = nil }
                    )
                    .textContentType(.oneTimeCode)

                    Toggle("connect.address.fixed", isOn: $usesOnlyConfiguredAddress)

                    if automaticallyTrustsLocalHTTPSCertificate {
                        Label {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("connect.local_https_auto_trust")
                                Text("connect.local_https_auto_trust.inline_hint")
                                    .font(.caption)
                                    .foregroundStyle(DeviceInformationStyle.note)
                            }
                        } icon: {
                            Image(systemName: "lock.shield")
                                .foregroundStyle(.secondary)
                        }
                    } else {
                        Toggle(isOn: $allowsSelfSignedCertificates) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("connect.trust_self_signed")
                                if allowsSelfSignedCertificates, accessLocation == .remote {
                                    Text("connect.trust_self_signed.public_warning")
                                        .font(.caption)
                                        .foregroundStyle(AppTheme.accent)
                                        .fixedSize(horizontal: false, vertical: true)
                                } else {
                                    Text("connect.trust_self_signed.inline_hint")
                                        .font(.caption)
                                        .foregroundStyle(DeviceInformationStyle.note)
                                }
                            }
                        }
                        .disabled(connectionProtocol == .http)
                    }

                    Toggle("connect.remember.filled", isOn: $rememberedLogin.rememberFilledDetails)
                    Toggle("connect.remember.password", isOn: $rememberedLogin.rememberPassword)
                        .disabled(!rememberedLogin.rememberFilledDetails)

                    NavigationLink {
                        AgentSetupGuideView()
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Label("connect.agent.optional_entry", systemImage: "antenna.radiowaves.left.and.right")
                            Text("connect.agent.optional_hint")
                                .font(.caption)
                                .foregroundStyle(DeviceInformationStyle.note)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .accessibilityIdentifier("connect.agent.separate_entry")
                }
            } footer: {
                VStack(alignment: .leading, spacing: 4) {
                    if usesOnlyConfiguredAddress { Text("connect.address.fixed.hint") }
                    Text("connect.remember.hint")
                }
            }.nastartListSection()
        }
        .frame(maxWidth: 560)
        .frame(maxWidth: .infinity)
        .disabled(isConnecting)
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 0) {
                Divider()
                VStack(spacing: 8) {
                    if !errorMessage.isEmpty {
                        inlineBottomErrorBanner
                    }
                    connectButton
                }
                .frame(maxWidth: 560)
                .padding(.horizontal, 16)
                .padding(.top, 10)
                .padding(.bottom, 8)
            }
            .frame(maxWidth: .infinity)
            .background(AppTheme.groupedBackground)
        }
        .nastartStackedPageList()
        .navigationTitle(isRecovery ? "connect.repair.nav" : "connect.nav")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if showsCancelButton {
                ToolbarItem(placement: .navigationBarLeading) {
                    MediaNavigationActionButton(Text("action.cancel")) {
                        cancelConnectionAttempt()
                        dismiss()
                    }
                    .accessibilityIdentifier("connect.form.cancel")
                }
            }
        }
        .onAppear {
            loadRememberedLoginIfNeeded()
        }
        .onDisappear(perform: cancelConnectionAttempt)
    }

    private var hostValidationKey: LocalizedStringKey? {
        if usesLocalOnlyHostInRemoteMode {
            return "connect.validation.host_local_remote"
        }
        if hasEditedHost && host.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return "connect.validation.host_required"
        }
        return nil
    }

    private var portValidationKey: LocalizedStringKey? {
        if hasEditedPort && !isPortValid {
            return "connect.validation.port_range"
        }
        return !isPortValid ? "connect.validation.port_range" : nil
    }

    private func fieldValidationMessage(_ key: LocalizedStringKey, identifier: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Image(systemName: "exclamationmark.circle.fill")
                .font(.caption)
                .foregroundStyle(AppTheme.statusWarning)
                .accessibilityHidden(true)
            Text(key)
                .font(.caption)
                .foregroundStyle(DeviceInformationStyle.note)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(identifier)
    }

    private var inlineBottomErrorBanner: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 6) {
                    ScrollView(.vertical) {
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(AppTheme.statusWarning)
                                .padding(.top, 2)
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(errorMessage)
                                    .font(.caption)
                                    .foregroundStyle(.primary)
                                    .fixedSize(horizontal: false, vertical: true)
                                Text("connect.inline.preserved_hint")
                                    .font(.caption2)
                                    .foregroundStyle(DeviceInformationStyle.note)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    .frame(maxHeight: 132)
                    if canConnect {
                        Button("connect.status.retry") {
                            focusedField = nil
                            connectDSM()
                        }
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AppTheme.accentDeep)
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                        .contentShape(Rectangle())
                        .accessibilityIdentifier("connect.inline.retry")
                    }
                }
            } else {
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(AppTheme.statusWarning)
                        .padding(.top, 2)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(errorMessage)
                            .font(.caption)
                            .foregroundStyle(.primary)
                            .fixedSize(horizontal: false, vertical: true)
                        Text("connect.inline.preserved_hint")
                            .font(.caption2)
                            .foregroundStyle(DeviceInformationStyle.note)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 4)
                    if canConnect {
                        Button("connect.status.retry") {
                            focusedField = nil
                            connectDSM()
                        }
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AppTheme.accentDeep)
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                        .accessibilityIdentifier("connect.inline.retry")
                    }
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("connect.inline.error")
    }

    private var passwordInputField: some View {
        Group {
            if showsPassword {
                TextField("connect.input.password", text: $password)
            } else {
                SecureField("connect.input.password", text: $password)
            }
        }
        .textContentType(.password)
        .textInputAutocapitalization(.never)
        .autocorrectionDisabled()
        .multilineTextAlignment(.leading)
        .focused($focusedField, equals: .password)
        .submitLabel(.go)
        .onSubmit {
            if canConnect { connectDSM() }
        }
        .accessibilityIdentifier("connect.field.password")
    }

    private var passwordToggleButton: some View {
        Button {
            showsPassword.toggle()
        } label: {
            Image(systemName: showsPassword ? "eye.slash" : "eye")
                .foregroundStyle(DeviceInformationStyle.note)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(showsPassword ? "connect.password.hide" : "connect.password.show"))
    }

    @ViewBuilder
    private func formTextField(
        titleKey: String,
        placeholderKey: String,
        text: Binding<String>,
        keyboardType: UIKeyboardType,
        identifier: String? = nil,
        field focusTarget: ConnectionField? = nil,
        submitLabel: SubmitLabel = .next,
        onSubmit: (() -> Void)? = nil
    ) -> some View {
        let baseField = TextField(LocalizedStringKey(placeholderKey), text: text)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .keyboardType(keyboardType)
            .multilineTextAlignment(.leading)
            .submitLabel(submitLabel)
            .onSubmit { onSubmit?() }
            .accessibilityIdentifier(identifier ?? "")

        let field = Group {
            if let focusTarget {
                baseField.focused($focusedField, equals: focusTarget)
            } else {
                baseField
            }
        }

        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 6) {
                Text(LocalizedStringKey(titleKey))
                    .foregroundStyle(.primary)
                field
            }
            .padding(.vertical, 2)
        } else {
            HStack(spacing: 12) {
                Text(LocalizedStringKey(titleKey))
                    .frame(minWidth: 76, alignment: .leading)
                    .foregroundStyle(.primary)
                field
            }
        }
    }

    private var connectButton: some View {
        Button {
            connectDSM()
        } label: {
            HStack {
                if isConnecting {
                    ProgressView()
                        .tint(.white)
                }
                Text(LocalizedStringKey(
                    isConnecting
                        ? connectionStatusKey
                        : (isRecovery ? "connect.repair.action" : "connect.action")
                ))
                    .font(.headline.weight(.semibold))
            }
        }
        .buttonStyle(NastartPrimaryButtonStyle())
        .disabled(!canConnect)
        .accessibilityIdentifier("connect.form.submit")
    }

    private var canConnect: Bool {
        !isConnecting
            && !host.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !account.isEmpty
            && !password.isEmpty
            && isPortValid
            && !usesLocalOnlyHostInRemoteMode
    }

    private var usesLocalOnlyHostInRemoteMode: Bool {
        guard accessLocation == .remote else { return false }
        guard let normalizedHost = normalizedHostForValidation else { return false }
        return Self.isLocalOnlyHost(normalizedHost)
    }

    private var normalizedHostForValidation: String? {
        let trimmed = host.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let candidate = trimmed.contains("://") ? trimmed : "https://\(trimmed)"
        return URLComponents(string: candidate)?.host ?? trimmed
    }

    private var isPortValid: Bool {
        let trimmed = port.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return true }
        guard let value = Int(trimmed) else { return false }
        return (1...65_535).contains(value)
    }

    private var defaultPort: String {
        if accessLocation == .remote {
            return connectionProtocol == .http ? "80" : "443"
        }
        return connectionProtocol == .http ? "5000" : "5001"
    }

    private var composedAddress: String {
        let trimmedHost = host.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmedHost.contains("://") {
            return trimmedHost
        }

        var components = URLComponents()
        components.scheme = defaultSchemeForCurrentLocation
        components.host = trimmedHost
        if let portValue = Int(port.trimmingCharacters(in: .whitespacesAndNewlines)),
           (1...65_535).contains(portValue) {
            components.port = portValue
        }
        let normalizedPath = normalizedBasePath
        if !normalizedPath.isEmpty {
            components.path = normalizedPath
        }
        return components.string ?? "\(defaultSchemeForCurrentLocation)://\(trimmedHost)"
    }

    private var normalizedBasePath: String {
        let trimmed = basePath.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed != "/" else { return "" }
        return trimmed.hasPrefix("/") ? trimmed : "/\(trimmed)"
    }

    @MainActor
    private func cancelConnectionAttempt() {
        guard let connectionAttemptID else { return }
        connectionTask?.cancel()
        connectionStore.cancelDSMConnectionAttempt(ownedBy: connectionAttemptID)
        self.connectionAttemptID = nil
        connectionTask = nil
        isConnecting = false
    }

    @MainActor
    private func connectDSM() {
        guard connectionAttemptID == nil else { return }
        let remember = rememberedLogin
        let operationID = dataStore.beginDSMConnectionAttempt(using: connectionStore)
        connectionAttemptID = operationID
        isConnecting = true
        connectionStatusKey = "connect.review.authenticating"
        errorMessage = ""
        connectionTask = Task {
            var unpublishedSession: DSMSession?
            defer {
                if connectionAttemptID == operationID {
                    connectionAttemptID = nil
                    connectionTask = nil
                    isConnecting = false
                }
            }
            do {
                guard !usesLocalOnlyHostInRemoteMode else {
                    throw DSMConnectionInputError.remoteLocalOnlyHost
                }
                #if DEBUG
                if ProcessInfo.processInfo.arguments.contains("--offline-ui-connection-fail") {
                    throw URLError(.cannotConnectToHost)
                }
                #endif
                let baseURL = try DSMClient.normalizedBaseURL(
                    from: composedAddress,
                    defaultScheme: defaultSchemeForCurrentLocation
                )
                let effectiveAllowsSelfSignedCertificates = allowsSelfSignedCertificates
                    || Self.shouldAutomaticallyTrustLocalHTTPSCertificate(for: baseURL)
                let endpoints = DSMConnectionEndpoints(
                    primaryDomain: NetworkHostClassifier.isPrivate(baseURL.host) ? nil : baseURL,
                    lanAddress: NetworkHostClassifier.isPrivate(baseURL.host) ? baseURL : nil
                )
                let loginResult = try await DSMClient.login(
                    endpoints: endpoints,
                    allowsSelfSignedCertificates: effectiveAllowsSelfSignedCertificates,
                    account: account,
                    password: password,
                    oneTimeCode: oneTimeCode
                )
                let mainSession = loginResult.session
                unpublishedSession = mainSession
                guard connectionStore.ownsDSMConnectionAttempt(operationID) else { throw CancellationError() }
                let savedOneTimeCode = oneTimeCode
                let credential = StoredNASCredential(baseURLString: baseURL.absoluteString,
                    account: account, password: password, useAgent: false,
                    allowsSelfSignedCertificates: effectiveAllowsSelfSignedCertificates,
                    deviceID: mainSession.deviceID, endpoints: mainSession.endpoints,
                    lastKnownRoute: mainSession.actualRoute,
                    usesOnlyConfiguredAddress: usesOnlyConfiguredAddress)
                try remember.commit(credential: credential,
                    saveCredential: KeychainStore.shared.saveNASCredential,
                    removeCredential: KeychainStore.shared.removeNASCredentials) {
                    rememberSuccessfulConnection(remember, baseURL: baseURL, credential: credential)
                }
                connectionStatusKey = "connect.review.connected"
                dataStore.activateDSMSession(session: mainSession, useAgent: false)
                connectionStore.connect(device: dataStore.device, session: mainSession)
                unpublishedSession = nil
                connectionAttemptID = nil
                isConnecting = false
                connectionTask = nil
                onConnected()
                dismiss()

                Task {
                    try? await dataStore.finishDSMConnection(loginResult, credential: credential,
                        operationID: operationID, using: connectionStore, useAgent: false,
                        saveCredential: remember.rememberPassword, oneTimeCode: savedOneTimeCode)
                }
            } catch is CancellationError {
                if let session = unpublishedSession {
                    await DSMConnectionOperations().logout(session, connectionStore)
                }
            } catch {
                if let session = unpublishedSession {
                    await DSMConnectionOperations().logout(session, connectionStore)
                }
                guard !Task.isCancelled, connectionStore.ownsDSMConnectionAttempt(operationID) else { return }
                errorMessage = connectionErrorMessage(for: error)
            }
        }
    }

    private var defaultSchemeForCurrentLocation: String {
        accessLocation == .remote ? DSMConnectionProtocol.https.rawValue : connectionProtocol.rawValue
    }

    private func loadRememberedLoginIfNeeded() {
        guard !didLoadRememberedLogin else { return }
        didLoadRememberedLogin = true
        rememberedLogin = DSMRememberedLoginDraft(rememberNAS: savedRememberNAS,
            rememberAccount: savedRememberAccount, rememberPassword: savedRememberPassword)

        if let location = DSMConnectionLocation(rawValue: rememberedLocationRaw) {
            accessLocation = location
        }
        if let rememberedProtocol = DSMConnectionProtocol(rawValue: rememberedProtocolRaw) {
            connectionProtocol = rememberedProtocol
        }
        #if DEBUG
        // Offline roots use a separate preferences suite. Skip the shared Keychain too.
        let credential = connectionStore.isOfflineFixture ? nil : KeychainStore.shared.loadNASCredential()
        #else
        let credential = KeychainStore.shared.loadNASCredential()
        #endif
        usesOnlyConfiguredAddress = credential?.usesOnlyConfiguredAddress ?? rememberedUsesOnlyConfiguredAddress
        allowsSelfSignedCertificates = DSMCertificateTrustPolicy.initialToggle(
            savedTrust: credential?.allowsSelfSignedCertificates ?? rememberedAllowsSelfSignedCertificates,
            savedAddress: credential?.baseURLString ?? rememberedHost)
        if accessLocation == .remote {
            connectionProtocol = .https
        }

        if rememberedLogin.rememberNAS, host.isEmpty {
            host = credential?.baseURLString ?? rememberedHost
            adoptAddressInput(from: host)
        }
        if rememberedLogin.rememberAccount, account.isEmpty {
            account = credential?.account ?? rememberedAccount
        }
        if rememberedLogin.rememberPassword, password.isEmpty {
            password = credential?.password ?? ""
        }
        if !basePath.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || usesOnlyConfiguredAddress {
            showsAdvancedOptions = true
        }
    }

    private var automaticallyTrustsLocalHTTPSCertificate: Bool {
        guard !host.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              let url = try? DSMClient.normalizedBaseURL(
                from: composedAddress,
                defaultScheme: defaultSchemeForCurrentLocation
              )
        else {
            return false
        }
        return Self.shouldAutomaticallyTrustLocalHTTPSCertificate(for: url)
    }

    private static func shouldAutomaticallyTrustLocalHTTPSCertificate(for url: URL) -> Bool {
        url.scheme?.lowercased() == "https" && NetworkHostClassifier.isPrivate(url.host)
    }

    private func rememberSuccessfulConnection(
        _ remember: DSMRememberedLoginDraft,
        baseURL: URL,
        credential: StoredNASCredential
    ) {
        savedRememberNAS = remember.rememberNAS
        savedRememberAccount = remember.rememberAccount
        savedRememberPassword = remember.rememberPassword
        if remember.rememberNAS {
            rememberedHost = credential.baseURLString
            rememberedLocationRaw = NetworkHostClassifier.isPrivate(baseURL.host)
                ? DSMConnectionLocation.local.rawValue
                : DSMConnectionLocation.remote.rawValue
            rememberedProtocolRaw = baseURL.scheme?.lowercased() ?? defaultSchemeForCurrentLocation
            rememberedAllowsSelfSignedCertificates = credential.allowsSelfSignedCertificates
            rememberedUsesOnlyConfiguredAddress = credential.usesOnlyConfiguredAddress
        } else {
            rememberedHost = ""
            rememberedLocationRaw = DSMConnectionLocation.remote.rawValue
            rememberedProtocolRaw = DSMConnectionProtocol.https.rawValue
            rememberedAllowsSelfSignedCertificates = false
            rememberedUsesOnlyConfiguredAddress = false
        }

        rememberedAccount = remember.rememberAccount ? credential.account : ""
    }

    private func adoptAddressInput(from value: String) {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let hasExplicitScheme = trimmed.contains("://")
        let urlText = hasExplicitScheme ? trimmed : "https://\(trimmed)"
        guard
            let components = URLComponents(string: urlText),
            let hostValue = components.host,
            !hostValue.isEmpty
        else {
            return
        }
        let hostChanged = host.caseInsensitiveCompare(hostValue) != .orderedSame
        let parsedLocation: DSMConnectionLocation = NetworkHostClassifier.isPrivate(hostValue)
            ? .local
            : .remote
        if hostChanged {
            host = hostValue
            accessLocation = parsedLocation
        }
        if hasExplicitScheme,
           let scheme = components.scheme?.lowercased(),
           let parsedProtocol = DSMConnectionProtocol(rawValue: scheme) {
            if parsedProtocol == .http {
                accessLocation = .local
            }
            connectionProtocol = parsedProtocol
            if parsedProtocol == .http {
                allowsSelfSignedCertificates = false
            }
        } else if parsedLocation == .local,
                  components.port == 5_000 {
            connectionProtocol = .http
        } else if accessLocation == .remote {
            connectionProtocol = .https
        }
        if let parsedPort = components.port {
            let parsedPortText = "\(parsedPort)"
            if port != parsedPortText {
                port = parsedPortText
            }
            portWasEdited = true
        } else if hasExplicitScheme {
            portWasEdited = false
            port = defaultPort
        } else if !portWasEdited {
            refreshDefaultPortIfNeeded()
        }
        let parsedPath = components.path == "/" ? "" : components.path
        if hasExplicitScheme || !parsedPath.isEmpty {
            basePath = parsedPath
        }
    }

    private func refreshDefaultPortIfNeeded() {
        guard !portWasEdited else { return }
        let trimmed = port.trimmingCharacters(in: .whitespacesAndNewlines)
        let commonDefaults = ["", "443", "5000", "5001"]
        guard commonDefaults.contains(trimmed) else { return }
        port = defaultPort
    }

    private func connectionErrorMessage(for error: Error) -> String {
        if let inputError = error as? DSMConnectionInputError {
            switch inputError {
            case .remoteLocalOnlyHost:
                return NSLocalizedString("connect.error.remote_local_host", comment: "")
            }
        }
        guard let urlError = error as? URLError else {
            return error.localizedDescription
        }
        switch urlError.code {
        case .networkConnectionLost, .cannotConnectToHost, .timedOut, .notConnectedToInternet:
            let key = accessLocation == .remote
                ? "connect.error.remote_unreachable"
                : "connect.error.local_unreachable"
            return NSLocalizedString(key, comment: "")
        case .serverCertificateUntrusted, .serverCertificateHasBadDate,
                .serverCertificateHasUnknownRoot, .secureConnectionFailed:
            return NSLocalizedString("connect.error.certificate", comment: "")
        default:
            return error.localizedDescription
        }
    }

    private static func isLocalOnlyHost(_ host: String) -> Bool {
        var normalized = host.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if normalized.hasPrefix("[") && normalized.hasSuffix("]") {
            normalized.removeFirst()
            normalized.removeLast()
        }
        normalized = normalized.split(separator: "%", maxSplits: 1).first.map(String.init) ?? normalized
        return normalized == "localhost"
            || normalized.hasSuffix(".local")
            || normalized.hasSuffix(".lan")
            || normalized.hasSuffix(".internal")
            || normalized.hasSuffix(".home.arpa")
            || (!normalized.contains(".") && !NetworkHostClassifier.isLiteralAddress(normalized))
    }

    private func fallbackSnapshot(baseURL: URL, session: DSMSession) -> DSMDataSnapshot {
        let trimmedHost = baseURL.host?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let displayName = trimmedHost.isEmpty ? "DSM" : trimmedHost
        let device = NASDevice(
            id: UUID(),
            name: displayName,
            subtitle: "DSM",
            model: nil,
            dsmVersion: nil,
            mode: .dsmOnly,
            cpu: nil,
            memory: nil,
            memoryUsedText: nil,
            memoryTotalText: nil,
            storageUsed: nil,
            storageUsedText: nil,
            storageTotalText: nil,
            storageFreeText: "-",
            uptimeMinutes: nil,
            temperatureText: nil,
            certificate: nil,
            sshStatus: .unavailable
        )
        let dsmService = LaunchpadService(
            id: UUID(uuidString: "A1F38D26-9B9F-43B3-965F-001A21D22401") ?? UUID(),
            name: "DSM",
            iconText: "DSM",
            category: .favorites,
            status: .online,
            subtitle: "service.dsm.subtitle",
            detail: "service.dsm.detail",
            isMedia: false,
            cpu: nil,
            memoryText: nil,
            endpoint: session.baseURL,
            source: .dsm
        )
        return DSMDataSnapshot(
            device: device,
            services: [dsmService],
            containers: [],
            files: [],
            tasks: [],
            videoLibraryItems: [],
            audioLibraryItems: [],
            discoveredDevices: [],
            containerInventoryAvailable: false,
            packageInventoryAvailable: false,
            reverseProxyInventoryAvailable: false,
            agentHealth: nil
        )
    }

    private func connectionFieldLabel(_ key: String, optional: Bool = false) -> some View {
        HStack(spacing: 6) {
            Text(LocalizedStringKey(key))
                .font(.subheadline.weight(.medium))
            if optional {
                Text("connect.optional")
                    .font(.caption)
                    .foregroundStyle(DeviceInformationStyle.note)
            }
        }
        .padding(.bottom, -8)
    }
}

private struct LANDiscoveryView: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var selectedHost: String
    @StateObject private var discoveryService = LANDiscoveryService()

    var body: some View {
        List {
            Section {
                Text("connect.scan.description")
                    .font(.subheadline)
                    .foregroundStyle(DeviceInformationStyle.note)
                    .padding(.vertical, 6)
            }.nastartListSection()

            Section {
                if discoveryService.devices.isEmpty {
                    VStack(spacing: 10) {
                        if discoveryService.isSearching {
                            ProgressView()
                            Text("connect.scan.searching")
                        } else {
                            Image(systemName: discoveryService.errorKey == nil ? "server.rack" : "exclamationmark.triangle")
                                .font(.title2)
                            Text(LocalizedStringKey(discoveryService.errorKey ?? "connect.scan.empty"))
                                .multilineTextAlignment(.center)
                            Button("connect.scan.retry") {
                                discoveryService.start()
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                    .font(.subheadline)
                    .foregroundStyle(DeviceInformationStyle.note)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 22)
                } else {
                    ForEach(discoveryService.devices) { device in
                        HStack(spacing: 12) {
                            Image(systemName: "server.rack")
                                .frame(width: 36, height: 36)
                                .nastartSurface()
                                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            VStack(alignment: .leading, spacing: 4) {
                                Text(device.name)
                                    .font(.body.weight(.medium))
                                Text(device.host)
                                    .font(.caption)
                                    .foregroundStyle(DeviceInformationStyle.note)
                            }
                            Spacer()
                            Button("connect.scan.use") {
                                selectedHost = device.host
                                dismiss()
                            }
                            .buttonStyle(.bordered)
                            .tint(AppTheme.accent)
                        }
                        .padding(.vertical, 3)
                    }
                }
            } header: {
                Text("connect.scan.results")
            }.nastartListSection()
        }
        .nastartStackedPageList()
        .navigationTitle("connect.scan.title")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            discoveryService.start()
        }
        .onDisappear {
            discoveryService.stop()
        }
    }
}

private extension View {
    func connectionInputStyle() -> some View {
        self
            .padding(.horizontal, 13)
            .frame(minHeight: 48)
            .background(Color(.tertiarySystemFill))
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(AppTheme.hairline, lineWidth: 1)
            }
    }

    func connectionSectionStyle() -> some View {
        self
            .padding(16)
            .nastartSurface()
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

struct AgentSetupGuideView: View {
    private enum ConnectionMethod: String, CaseIterable, Identifiable {
        case lanDiscovery
        case qrCode
        case directAddress

        var id: String { rawValue }
    }

    private static let showConfigCommand = "docker exec nastart-agent nastart-agent show-config 2>/dev/null || nastart-agent show-config"

    @EnvironmentObject private var connectionStore: NASConnectionStore
    @EnvironmentObject private var dataStore: AppDataStore
    @State private var method: ConnectionMethod = .lanDiscovery
    @State private var agentAddress = ""
    @State private var pairingCode = ""
    @State private var allowsSelfSignedCertificates = false
    @State private var isPairing = false
    @State private var resultMessage: String?
    @State private var errorMessage: String?
    @State private var showInstallWizard = false
    @State private var copiedShowConfig = false
    @State private var confirmDisconnect = false
    @StateObject private var agentDiscovery = AgentLANDiscovery()
    @State private var showAgentScanner = false
    @State private var isOpeningAgentScanner = false
    @State private var scanErrorKey: String?

    var body: some View {
        List {
            // My Servers 4-step strip + Install Wizard CTA
            Section {
                VStack(alignment: .leading, spacing: 10) {
                    Text("connect.agent.description")
                        .font(.subheadline)
                        .foregroundStyle(AppTheme.secondaryInk)
                        .fixedSize(horizontal: false, vertical: true)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            stepChip("① 装服务", active: true)
                            Image(systemName: "chevron.right").font(.caption2).foregroundStyle(AppTheme.secondaryInk)
                            stepChip("② 看码/扫码", active: true)
                            Image(systemName: "chevron.right").font(.caption2).foregroundStyle(AppTheme.secondaryInk)
                            stepChip("③ 选方式配对", active: true)
                            Image(systemName: "chevron.right").font(.caption2).foregroundStyle(AppTheme.secondaryInk)
                            stepChip("④ 本机加密存", active: false)
                        }
                    }

                    VStack(spacing: 8) {
                        Button {
                            showInstallWizard = true
                        } label: {
                            Label("agent.install.title", systemImage: "shippingbox")
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                        }
                        .buttonStyle(NastartPillButtonStyle(size: .small, tone: .tonal, expandsHorizontally: true))

                        NavigationLink {
                            MobileSSHAgentInstallerView()
                        } label: {
                            Label("手机 SSH 部署", systemImage: "terminal")
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                        }
                        .buttonStyle(NastartPillButtonStyle(size: .small, tone: .tonal, expandsHorizontally: true))
                    }
                }
                .padding(.vertical, 4)
            }
            .nastartListSection()

            // Claude 3-choice aesthetic-style connection method cards (115x102 ratio)
            Section {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: AppTheme.controlSpacing) {
                        NastartChoiceCard(
                            title: "局域网发现",
                            symbol: "dot.radiowaves.left.and.right",
                            isSelected: method == .lanDiscovery,
                            badge: agentDiscovery.agents.isEmpty ? nil : "\(agentDiscovery.agents.count) 台在线"
                        ) {
                            method = .lanDiscovery
                        }
                        NastartChoiceCard(
                            title: "扫描二维码",
                            symbol: "qrcode.viewfinder",
                            isSelected: method == .qrCode
                        ) {
                            method = .qrCode
                        }
                        NastartChoiceCard(
                            title: "地址直连",
                            symbol: "link",
                            isSelected: method == .directAddress
                        ) {
                            method = .directAddress
                        }
                    }

                    // Direct guidance answering where pairing code / QR come from
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Label("配对码与二维码从哪看？", systemImage: "qrcode")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(AppTheme.primaryInk)
                            Spacer()
                            Button(copiedShowConfig ? "已复制命令" : "复制查码命令") {
                                UIPasteboard.general.string = Self.showConfigCommand
                                copiedShowConfig = true
                            }
                            .buttonStyle(NastartPillButtonStyle(size: .small, tone: .tonal))
                        }
                        Text(methodHintText)
                            .font(.caption)
                            .foregroundStyle(AppTheme.secondaryInk)
                    }
                    .padding(12)
                    .background(AppTheme.pillFillSubtle, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .padding(.vertical, 4)
            } header: {
                NastartSectionHeader40(title: "选择连接方式")
            }
            .nastartListSection()

            // Method-specific streamlined pairing workspace
            Section {
                if method == .lanDiscovery {
                    if agentDiscovery.isSearching && agentDiscovery.agents.isEmpty {
                        NastartSkeletonRows(rowCount: 2)
                    } else if agentDiscovery.agents.isEmpty {
                        NastartEmptyStateCard(
                            symbol: "network",
                            title: "暂未发现附近 Agent",
                            message: "确认手机与 NAS 在同一局域网，或先通过安装向导部署 Agent 后重试扫描。"
                        )
                    } else {
                        ForEach(agentDiscovery.agents) { agent in
                            Button {
                                if agentAddress != agent.address { pairingCode = "" }
                                agentAddress = agent.address
                                if let host = URLComponents(string: agent.address)?.host,
                                   NetworkHostClassifier.isPrivate(host),
                                   agent.address.lowercased().hasPrefix("https://") {
                                    allowsSelfSignedCertificates = true
                                }
                                scanErrorKey = nil
                                errorMessage = nil
                            } label: {
                                HStack(spacing: 12) {
                                    Image(systemName: agentAddress == agent.address ? "checkmark.circle.fill" : "server.rack")
                                        .foregroundStyle(agentAddress == agent.address ? AppTheme.accent : AppTheme.secondaryInk)
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(agent.name)
                                            .font(AppTheme.rowTitleFont.weight(.medium))
                                            .foregroundStyle(AppTheme.primaryInk)
                                        Text(agent.address)
                                            .font(.footnote)
                                            .foregroundStyle(AppTheme.secondaryInk)
                                        if let version = agent.version {
                                            Text(verbatim: "Agent v\(version)")
                                                .font(.caption)
                                                .foregroundStyle(AppTheme.secondaryInk)
                                        }
                                    }
                                    Spacer()
                                }
                                .padding(.vertical, 4)
                            }
                            .buttonStyle(.plain)
                            .disabled(isPairing)
                        }
                    }

                    HStack {
                        Button {
                            agentDiscovery.start()
                        } label: {
                            HStack(spacing: 6) {
                                if agentDiscovery.isSearching { ProgressView().controlSize(.small) }
                                Label("agent.discovery.action", systemImage: "arrow.clockwise")
                            }
                        }
                        .buttonStyle(NastartPillButtonStyle(size: .small, tone: .tonal))
                        .disabled(agentDiscovery.isSearching || isPairing)

                        Spacer()
                        if !agentAddress.isEmpty {
                            Text(agentAddress)
                                .font(.caption.monospaced())
                                .foregroundStyle(AppTheme.secondaryInk)
                                .lineLimit(1)
                        }
                    }
                } else if method == .qrCode {
                    VStack(spacing: 12) {
                        Button {
                            isOpeningAgentScanner = true
                            scanErrorKey = nil
                            Task {
                                scanErrorKey = await AgentQRScanner.availabilityError()
                                isOpeningAgentScanner = false
                                showAgentScanner = scanErrorKey == nil
                            }
                        } label: {
                            Label("agent.scan.action", systemImage: "qrcode.viewfinder")
                        }
                        .buttonStyle(NastartPillButtonStyle(size: .medium, tone: .inverted, expandsHorizontally: true))
                        .disabled(isPairing || isOpeningAgentScanner)

                        if let scanErrorKey {
                            Text(LocalizedStringKey(scanErrorKey))
                                .font(.footnote)
                                .foregroundStyle(.orange)
                        }
                        if !agentAddress.isEmpty {
                            HStack {
                                Text("已识别地址")
                                    .font(.caption)
                                    .foregroundStyle(AppTheme.secondaryInk)
                                Spacer()
                                Text(agentAddress)
                                    .font(.caption.monospaced())
                                    .foregroundStyle(AppTheme.primaryInk)
                            }
                        }
                    }
                    .padding(.vertical, 4)
                }

                if method == .directAddress || !agentAddress.isEmpty {
                    compactAgentTextField(
                        titleKey: "agent.address",
                        placeholderKey: "agent.address.placeholder",
                        text: $agentAddress,
                        keyboardType: .URL
                    )
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("agent.pairing_code")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(AppTheme.secondaryInk)
                    NastartSixDigitOTPEntry(code: $pairingCode)
                }
                .padding(.vertical, 4)

                Toggle("connect.trust_self_signed", isOn: $allowsSelfSignedCertificates)

                Button {
                    pairAgent()
                } label: {
                    HStack(spacing: 8) {
                        if isPairing { ProgressView().controlSize(.small) }
                        Label(
                            connectionStore.usesAgent ? "agent.action.repair" : "agent.action.pair",
                            systemImage: "link"
                        )
                    }
                }
                .buttonStyle(NastartPillButtonStyle(size: .medium, tone: .inverted, expandsHorizontally: true))
                .disabled(
                    isPairing
                        || agentAddress.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                        || pairingCode.count != 6
                )

                if let resultMessage {
                    Label(resultMessage, systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                }
                if let errorMessage {
                    Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                }
            } header: {
                NastartSectionHeader40(title: "agent.pairing.section")
            } footer: {
                Text("agent.pairing.footer")
            }
            .nastartListSection()

            if connectionStore.usesAgent {
                Section {
                    LabeledContent("agent.connected_host") {
                        Text(connectionStore.agentConnection?.hostIdentity ?? "-")
                            .foregroundStyle(.green)
                    }
                    Button(role: .destructive) {
                        confirmDisconnect = true
                    } label: {
                        Label("agent.action.disconnect", systemImage: "link.badge.minus")
                    }
                    .confirmationDialog("确认断开 Nastart Agent？", isPresented: $confirmDisconnect, titleVisibility: .visible) {
                        Button("agent.action.disconnect", role: .destructive) {
                            connectionStore.disconnectAgent()
                            Task { await dataStore.handleAgentDisconnected(using: connectionStore) }
                            resultMessage = NSLocalizedString("agent.disconnected", comment: "")
                        }
                        Button("action.cancel", role: .cancel) {}
                    } message: {
                        Text("断开后将仅使用 DSM 基础通道，已发现容器与实时主机监控指标会暂时隐藏，可随时重新配对恢复。")
                    }
                }
                .nastartListSection()
            }
        }
        .nastartCompactListSpacing()
        .nastartStackedPageList()
        .navigationTitle("connect.agent.guide")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            agentDiscovery.start()
            guard agentAddress.isEmpty else { return }
            if let connection = connectionStore.agentConnection {
                agentAddress = connection.baseURLString
                allowsSelfSignedCertificates = connection.allowsSelfSignedCertificates
            } else if let host = connectionStore.dsmSession?.baseURL.host {
                var address = URLComponents()
                address.scheme = "https"
                address.host = host
                address.port = 8787
                agentAddress = address.string ?? ""
            }
        }
        .sheet(isPresented: $showInstallWizard) {
            NavigationStack {
                AgentInstallWizard(brand: connectionStore.dsmSession == nil ? .linux : .synology,
                                   copyCommand: { UIPasteboard.general.string = $0 }) {
                    showInstallWizard = false
                    agentDiscovery.start()
                }
                .nastartPageTheme()
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        MediaNavigationActionButton(Text("action.cancel")) {
                            showInstallWizard = false
                        }
                    }
                }
            }
        }
        .onDisappear { agentDiscovery.stop() }
        .sheet(isPresented: $showAgentScanner) {
            NavigationStack {
                AgentQRScanner { value in
                    showAgentScanner = false
                    guard let value else {
                        scanErrorKey = "agent.scan.unavailable"
                        return
                    }
                    guard let configuration = AgentPairingQR.parse(value) else {
                        scanErrorKey = "agent.scan.invalid"
                        return
                    }
                    agentAddress = configuration.address
                    pairingCode = configuration.code
                    if let host = URLComponents(string: configuration.address)?.host,
                       NetworkHostClassifier.isPrivate(host) {
                        allowsSelfSignedCertificates = true
                    }
                    errorMessage = nil
                    resultMessage = nil
                }
                .navigationTitle("agent.scan.action")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        MediaNavigationActionButton(Text("action.cancel")) { showAgentScanner = false }
                    }
                }
            }
        }
    }

    private var methodHintText: String {
        switch method {
        case .lanDiscovery:
            return "不必去 Docker 分页日志翻找：在 NAS 终端运行 nastart-agent show-config（或打开群晖套件主页），即可直接看到 6 位配对码；点选下方发现的设备后直接输入即可。"
        case .qrCode:
            return "在 NAS 终端运行 nastart-agent show-config 后终端会直接绘制二维码；扫描后会自动填入地址、6 位配对码并默认开启内网自签信任。"
        case .directAddress:
            return "适用于远程域名、反向代理或 Tailscale 接入，同样通过 nastart-agent show-config 获取 6 位配对码后直连配对。"
        }
    }

    private func stepChip(_ title: String, active: Bool) -> some View {
        Text(title)
            .font(.caption2.weight(active ? .semibold : .regular))
            .foregroundStyle(active ? AppTheme.accent : AppTheme.secondaryInk)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
    }

    private func pairAgent() {
        errorMessage = nil
        resultMessage = nil
        isPairing = true
        Task {
            do {
                guard let url = UserConfiguredServiceURLPolicy.normalizedURL(from: agentAddress) else {
                    throw AgentClientError.invalidAddress
                }
                let client = try AgentClient(
                    baseURL: url,
                    allowsSelfSignedCertificates: allowsSelfSignedCertificates
                )
                let connection = try await client.pair(
                    code: pairingCode,
                    allowsSelfSignedCertificates: allowsSelfSignedCertificates
                )
                let handshake = try await client.handshake(connection: connection)
                try await MainActor.run {
                    try connectionStore.connectAgent(connection)
                }
                await dataStore.applyPairedAgentConnection(
                    connection,
                    handshake: handshake,
                    using: connectionStore
                )
                await MainActor.run {
                    pairingCode = ""
                    resultMessage = NSLocalizedString("agent.pairing.success", comment: "")
                    isPairing = false
                }
            } catch {
                await MainActor.run {
                    if let error = error as? AgentClientError {
                        errorMessage = error.localizedDescription
                    } else if error is URLError {
                        errorMessage = NSLocalizedString("agent.health.unreachable", comment: "")
                    } else {
                        errorMessage = NSLocalizedString("agent.health.unknown", comment: "")
                    }
                    isPairing = false
                }
            }
        }
    }

    private func compactAgentTextField(
        titleKey: LocalizedStringKey,
        placeholderKey: LocalizedStringKey,
        text: Binding<String>,
        keyboardType: UIKeyboardType
    ) -> some View {
        HStack(spacing: 12) {
            Text(titleKey)
                .foregroundStyle(.primary)
            TextField(placeholderKey, text: text)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .keyboardType(keyboardType)
                .multilineTextAlignment(.trailing)
        }
    }
}
struct MobileSSHAgentInstallerView: View {
    @EnvironmentObject private var connectionStore: NASConnectionStore
    @EnvironmentObject private var dataStore: AppDataStore
    @State private var host = ""
    @State private var port = "22"
    @State private var username = ""
    @State private var password = ""
    @State private var pairingCode = ""
    @State private var inspectedIdentity: SSHHostIdentity?
    @State private var trustedHostKey: String?
    @State private var isInspecting = false
    @State private var isInstalling = false
    @State private var resultMessage: String?
    @State private var errorMessage: String?

    private var normalizedHost: String {
        let value = host.trimmingCharacters(in: .whitespacesAndNewlines)
        guard value.hasPrefix("["), value.hasSuffix("]") else { return value }
        return String(value.dropFirst().dropLast())
    }

    private var sshPort: Int? {
        Int(port).flatMap { (1...65_535).contains($0) ? $0 : nil }
    }

    private var hasTrustedCurrentKey: Bool {
        guard let inspectedIdentity, let trustedHostKey else { return false }
        return inspectedIdentity.openSSHKey == trustedHostKey
    }

    var body: some View {
        Form {
            Section {
                compactSSHTextField(
                    titleKey: "agent.ssh.host",
                    placeholderKey: "agent.ssh.host.example",
                    text: $host,
                    keyboardType: .URL
                )
                compactSSHTextField(
                    titleKey: "agent.ssh.port",
                    placeholderKey: "agent.ssh.port.example",
                    text: $port,
                    keyboardType: .numberPad
                )
                compactSSHTextField(
                    titleKey: "agent.ssh.username",
                    placeholderKey: "agent.ssh.username.example",
                    text: $username,
                    keyboardType: .asciiCapable
                )
                HStack(spacing: 12) {
                    Text("agent.ssh.password")
                    SecureField("agent.ssh.password.example", text: $password)
                        .textContentType(.password)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .multilineTextAlignment(.trailing)
                }
                compactSSHTextField(
                    titleKey: "agent.pairing_code",
                    placeholderKey: "agent.pairing_code.placeholder",
                    text: $pairingCode,
                    keyboardType: .numberPad
                )
            } header: {
                Text("agent.ssh.connection.section")
            } footer: {
                Text("agent.ssh.connection.footer")
            }.nastartListSection()

            Section {
                Button {
                    inspectHostKey()
                } label: {
                    HStack {
                        if isInspecting { ProgressView() }
                        Label("agent.ssh.inspect", systemImage: "checkmark.shield")
                    }
                }
                .disabled(isInspecting || isInstalling || normalizedHost.isEmpty || sshPort == nil)

                if let identity = inspectedIdentity {
                    LabeledContent("agent.ssh.fingerprint") {
                        Text(identity.fingerprint)
                            .font(.caption.monospaced())
                            .textSelection(.enabled)
                    }
                    if hasTrustedCurrentKey {
                        Label("agent.ssh.trusted", systemImage: "checkmark.shield.fill")
                            .foregroundStyle(.green)
                    } else {
                        Button("agent.ssh.trust") {
                            trustInspectedHostKey()
                        }
                    }
                }
            } header: {
                Text("agent.ssh.host_key.section")
            } footer: {
                Text("agent.ssh.host_key.footer")
            }.nastartListSection()

            Section {
                Button {
                    installAndPair()
                } label: {
                    HStack {
                        if isInstalling { ProgressView() }
                        Label("agent.ssh.install", systemImage: "shippingbox.and.arrow.backward")
                    }
                }
                .disabled(
                    isInstalling
                        || !hasTrustedCurrentKey
                        || username.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                        || password.isEmpty
                        || pairingCode.count != 6
                )

                if let resultMessage {
                    Label(resultMessage, systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                }
                if let errorMessage {
                    Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                }
            } header: {
                Text("agent.ssh.install.section")
            } footer: {
                Text("agent.ssh.install.footer")
            }.nastartListSection()
        }
        .nastartStackedPageList()
        .navigationTitle("agent.mobile_ssh.title")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            guard host.isEmpty, let dsmHost = connectionStore.dsmSession?.baseURL.host else { return }
            host = dsmHost
            reloadTrustedHostKey()
        }
        .onChange(of: host) { _ in
            inspectedIdentity = nil
            reloadTrustedHostKey()
        }
        .onChange(of: port) { _ in
            inspectedIdentity = nil
            reloadTrustedHostKey()
        }
    }

    private func compactSSHTextField(
        titleKey: LocalizedStringKey,
        placeholderKey: LocalizedStringKey,
        text: Binding<String>,
        keyboardType: UIKeyboardType
    ) -> some View {
        HStack(spacing: 12) {
            Text(titleKey)
            TextField(placeholderKey, text: text)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .keyboardType(keyboardType)
                .multilineTextAlignment(.trailing)
        }
    }

    private func reloadTrustedHostKey() {
        guard let sshPort, !normalizedHost.isEmpty else {
            trustedHostKey = nil
            return
        }
        trustedHostKey = KeychainStore.shared.loadSSHHostKey(host: normalizedHost, port: sshPort)
    }

    private func inspectHostKey() {
        guard let sshPort else { return }
        isInspecting = true
        errorMessage = nil
        resultMessage = nil
        Task {
            do {
                let identity = try await SSHAgentInstaller.inspectHost(host: normalizedHost, port: sshPort)
                await MainActor.run {
                    inspectedIdentity = identity
                    reloadTrustedHostKey()
                    isInspecting = false
                }
            } catch {
                await MainActor.run {
                    errorMessage = error.localizedDescription
                    isInspecting = false
                }
            }
        }
    }

    private func trustInspectedHostKey() {
        guard let identity = inspectedIdentity, let sshPort else { return }
        do {
            try KeychainStore.shared.saveSSHHostKey(
                identity.openSSHKey,
                host: normalizedHost,
                port: sshPort
            )
            trustedHostKey = identity.openSSHKey
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func installAndPair() {
        guard let sshPort, let trustedHostKey else { return }
        isInstalling = true
        errorMessage = nil
        resultMessage = nil
        let installationPassword = password
        Task {
            do {
                _ = try await SSHAgentInstaller.install(
                    host: normalizedHost,
                    port: sshPort,
                    username: username,
                    password: installationPassword,
                    pairingCode: pairingCode,
                    trustedHostKey: trustedHostKey
                )
                let paired = try await AgentClient.pairInstalledAgent(
                    host: normalizedHost,
                    port: 8_787,
                    code: pairingCode
                )
                try await MainActor.run {
                    try connectionStore.connectAgent(paired.connection)
                }
                await dataStore.applyPairedAgentConnection(
                    paired.connection,
                    handshake: paired.handshake,
                    using: connectionStore
                )
                await MainActor.run {
                    password = ""
                    pairingCode = ""
                    resultMessage = NSLocalizedString("agent.ssh.install.success", comment: "")
                    isInstalling = false
                }
                DiagnosticLogStore.shared.record(
                    .info,
                    categoryKey: "diagnostics.category.agent",
                    messageKey: "diagnostics.agent.install_succeeded"
                )
            } catch {
                await MainActor.run {
                    password = ""
                    errorMessage = error.localizedDescription
                    isInstalling = false
                }
                DiagnosticLogStore.shared.record(
                    .warning,
                    categoryKey: "diagnostics.category.agent",
                    messageKey: "diagnostics.agent.install_failed",
                    details: ["error": String(describing: error)]
                )
            }
        }
    }
}
