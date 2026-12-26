import SwiftUI

struct DirectMediaPlayerSetupView: View {
    @Environment(\.appPlaybackHost) private var playbackHost
    @State private var address: String
    @State private var audioFallbackRequest: MediaPlaybackRequest?
    @State private var greenfieldPlaybackRequest: GreenfieldPlaybackLaunchRequest?
    @State private var showValidationError = false
    private let initialAddress: String
    private let onDraftChanged: (Bool) -> Void

    init(suggestedURL: URL?, onDraftChanged: @escaping (Bool) -> Void = { _ in }) {
        initialAddress = suggestedURL?.absoluteString ?? ""
        self.onDraftChanged = onDraftChanged
        _address = State(initialValue: initialAddress)
    }

    var body: some View {
        Form {
            Section {
                Text("player.direct.intro")
                    .font(.subheadline)
                    .foregroundStyle(DeviceInformationStyle.note)
                    .fixedSize(horizontal: false, vertical: true)
            }.nastartListSection()

            Section {
                TextField("player.url.placeholder", text: $address)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.URL)

                Button {
                    guard let url = normalizedURL else {
                        showValidationError = true
                        return
                    }
                    let request = MediaPlaybackRequest(url: url, title: url.lastPathComponent)
                    if request.isAudioOnly {
                        if let playbackHost {
                            playbackHost.openAudio(request)
                        } else {
                            audioFallbackRequest = request
                        }
                    } else {
                        playbackHost?.stopAudio()
                        PlayerOrientationController.prepareForPresentation(request.initialOrientationMode)
                        greenfieldPlaybackRequest = request.greenfieldPlaybackLaunchRequest()
                    }
                } label: {
                    Label("player.play_in_app", systemImage: "play.fill")
                }
            } footer: {
                Text("player.direct.footer")
                    .foregroundStyle(DeviceInformationStyle.note)
            }.nastartListSection()
        }
        .nastartInlineStackedPageList()
        .navigationTitle("player.open_stream")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: address) { onDraftChanged($0 != initialAddress) }
        .alert("player.url.invalid", isPresented: $showValidationError) {
            Button("action.ok", role: .cancel) {}
        }
        .fullScreenCover(item: $audioFallbackRequest) { request in
            StandaloneAudioPlayerView(request: request)
        }
        .greenfieldPlaybackCover(item: $greenfieldPlaybackRequest)
    }

    private var normalizedURL: URL? {
        let trimmed = address.trimmingCharacters(in: .whitespacesAndNewlines)
        guard
            let url = URL(string: trimmed),
            let scheme = url.scheme?.lowercased(),
            scheme == "http" || scheme == "https",
            url.host?.isEmpty == false,
            DirectMediaURLPolicy.canAttemptPlayback(url)
        else {
            return nil
        }
        return url
    }
}
