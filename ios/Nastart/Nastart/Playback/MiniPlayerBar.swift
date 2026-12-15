import SwiftUI

struct MiniPlayerBar: View {
    @ObservedObject var folder: FolderPlaybackSession
    let expand: () -> Void
    let close: () -> Void

    var body: some View {
        if let track = folder.audioTrack {
            MiniAudioTrackBar(track: track, session: track.session, canGoNext: folder.canGoNext,
                              expand: expand, next: { folder.next(from: track.request.id) }, close: close)
        }
    }
}

private struct MiniAudioTrackBar: View {
    @ObservedObject var track: AudioPlaybackTrack
    @ObservedObject var session: AudioPlaybackSession
    let canGoNext: Bool
    let expand: () -> Void
    let next: () -> Void
    let close: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            Button(action: expand) {
                HStack(spacing: 10) {
                    artwork
                    Text(track.display.title)
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
            }
            .accessibilityLabel(Text("audio.player.mini.expand \(track.display.title)"))
            .accessibilityIdentifier("audio.player.mini.expand")

            control(session.showsPauseControl ? "pause.fill" : "play.fill",
                    label: session.showsPauseControl ? "player.pause" : "player.play",
                    identifier: "play_pause", action: session.togglePlayback)
            control("forward.end.fill", label: "player.queue.next", identifier: "next", action: next)
                .disabled(!canGoNext)
                .opacity(canGoNext ? 1 : 0.35)
            control("xmark", label: "audio.player.mini.close", identifier: "close", action: close)
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 12)
        .frame(height: 60)
        .background(.regularMaterial, ignoresSafeAreaEdges: .bottom)
        .overlay(alignment: .top) { Divider() }
    }

    private var artwork: some View {
        ZStack {
            Color.secondary.opacity(0.14)
            if let artwork = track.artwork {
                Image(uiImage: artwork)
                    .resizable()
                    .scaledToFill()
            } else {
                Image(systemName: "music.note")
                    .foregroundStyle(.secondary)
            }
        }
        .frame(width: 44, height: 44)
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .accessibilityHidden(true)
    }

    private func control(_ symbol: String, label: LocalizedStringKey, identifier: String,
                         action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.body.weight(.semibold))
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(Text(label))
        .accessibilityIdentifier("audio.player.mini.\(identifier)")
    }
}
