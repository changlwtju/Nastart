#if os(iOS) || os(tvOS)
import SwiftUI

/// A full-screen player can cover its preparation view or enter PiP without
/// ending playback. Release the source on explicit close or final owner loss,
/// rather than on the covered view's transient onDisappear callback.
@MainActor private final class NetworkPlaybackOwner: ObservableObject {
    let preparation = PlaybackPreparationCoordinator<(source: NetworkMediaPlaybackSource, session: WebDAVPlaybackSession?)>()
    var session: WebDAVPlaybackSession?
    func stop() { preparation.close(); session?.stop(); session = nil }
    deinit { session?.stop() }
}

/// iOS hands the host a validated byte reader; the host owns decoder routing.
/// Keep the package bridge for tvOS until that host has a shared reader proxy.
@MainActor struct NetworkLibraryPlaybackView: View {
    let libraryID: UUID
    let expected: RemoteMediaEntry
    var fromBeginning = false
    let store: NetworkLibraryStore
    let nas: NetworkNASContext?
    let destination: (NetworkMediaPlaybackSource, @escaping () -> Void) -> AnyView
    @Environment(\.dismiss) private var dismiss
    @StateObject private var owner = NetworkPlaybackOwner()
    @State private var source: NetworkMediaPlaybackSource?
    @State private var error: String?
    @State private var retry = 0
    @State private var allowsRetry = false
    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if let source { destination(source, close) }
            else {
                VStack(spacing: 24) {
                    if let error {
                        Text(error).multilineTextAlignment(.center)
                        if allowsRetry {
                            Button("重试") { retry += 1 }
                                .accessibilityIdentifier("network.player.retry")
                        }
                    }
                    else { ProgressView("正在准备播放") }
                    Button(error == nil ? "取消" : "返回") { close() }
                        .buttonStyle(.borderedProminent)
                        .tint(Color(red: 0.72, green: 0.34, blue: 0.20))
                        .accessibilityIdentifier("network.player.close")
                }.padding(40).foregroundStyle(.white)
            }
        }.preferredColorScheme(.dark)
            .task(id: retry) {
                error = nil
                allowsRetry = false
                do {
                    guard let prepared = try await owner.preparation.prepare(operation: { checkCurrent in
                        guard let library = try await store.libraries().first(where: { $0.id == libraryID }) else {
                            throw NetworkMediaPlaybackError.staleFile
                        }
                        try checkCurrent()
                        let title = MediaCatalog.effectiveFile(expected, library: library).metadata?.title ?? expected.path.name
                        let reader: any NetworkMediaByteReader
                        if library.fileStationAccount != nil {
                            guard let nas else { throw NetworkMediaError.fileStationUnavailable }
                            reader = try await nas.playbackReader(for: library, file: expected)
                            guard let fresh = try await store.libraries().first(where: { $0.id == libraryID }),
                                  fresh.root == library.root, nas.matches(fresh), fresh.files.contains(expected) else {
                                throw NetworkMediaPlaybackError.staleFile
                            }
                        } else {
                            let credential = try NetworkCredentialVault.load(library)
                            reader = try networkMediaReader(library: library, file: expected, credential: credential)
                            if let ftp = reader as? FTPMediaResource { try await ftp.prepareForPlayback() }
                            if let dav = reader as? WebDAVMediaByteReader {
                                try await dav.prepareForPlayback()
                            }
                        }
                        try checkCurrent()
                        #if os(iOS)
                        return (try NetworkMediaPlaybackSource(library: library, file: expected,
                            reader: reader, title: title), nil)
                        #else
                        let bridge = WebDAVPlaybackSession(reader: reader)
                        owner.session = bridge
                        do {
                            let address = try await bridge.start()
                            return (try NetworkMediaPlaybackSource(library: library, file: expected,
                                playbackURL: address, title: title, validatedReader: reader), bridge)
                        } catch {
                            bridge.stop()
                            if owner.session === bridge { owner.session = nil }
                            throw error
                        }
                        #endif
                    }, discard: { [owner] prepared in
                        prepared.session?.stop()
                        if owner.session === prepared.session { owner.session = nil }
                    }) else { return }
                    var ready = prepared.source
                    ready.startsFromBeginning = fromBeginning
                    source = ready
                } catch {
                    guard !Task.isCancelled, !(error is CancellationError) else { return }
                    if let failure = error as? WebDAVPlaybackFailure {
                        self.error = failure.errorDescription
                        allowsRetry = true
                    }
                    else if let error = error as? NetworkMediaPlaybackError { self.error = error.errorDescription }
                    else if let error = error as? FTPReadError { self.error = error.errorDescription }
                    else if let error = error as? SMBReadError { self.error = error.errorDescription }
                    else if let error = error as? SFTPError { self.error = error.errorDescription }
                    else if case NetworkMediaError.fileStationUnavailable = error { self.error = NetworkMediaError.fileStationUnavailable.errorDescription }
                    else if case NetworkMediaError.http(401) = error { self.error = (error as? NetworkMediaError)?.errorDescription }
                    else if error is NetworkMediaError { self.error = networkL("无法准备此文件，请检查连接或重新整理媒体库。") }
                    else { self.error = networkL("播放准备未完成，请返回后重试。") }
                }
            }
        #if os(tvOS)
            .onExitCommand { close() }
        #endif
    }
    private func close() { owner.stop(); dismiss() }
}
#endif
