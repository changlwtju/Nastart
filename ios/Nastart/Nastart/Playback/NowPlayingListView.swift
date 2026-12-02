import SwiftUI

extension RepeatMode {
    var label: LocalizedStringKey {
        switch self {
        case .off: return "player.queue.repeat.off"
        case .all: return "player.queue.repeat.all"
        case .one: return "player.queue.repeat.one"
        }
    }

    var symbol: String { self == .one ? "repeat.1" : "repeat" }
}

struct FolderTransportControls {
    let title: String
    let repeatMode: RepeatMode
    let cycleRepeat: (() -> Void)?
    let previous: (() -> Void)?
    let next: (() -> Void)?
    let openQueue: () -> Void
}

struct FolderTransportRow<PlayButton: View>: View {
    let controls: FolderTransportControls
    var didInteract: () -> Void = {}
    @ViewBuilder let playButton: () -> PlayButton

    var body: some View {
        HStack(spacing: AppTheme.controlSpacing) {
            button(controls.repeatMode.symbol, label: "player.queue.repeat", id: "playback.queue.repeat",
                   action: controls.cycleRepeat)
                .foregroundStyle(controls.repeatMode == .off ? .white.opacity(0.45) : AppTheme.accent)
                .accessibilityValue(Text(controls.repeatMode.label))
            button("backward.end.fill", label: "player.queue.previous", id: "playback.queue.previous",
                   action: controls.previous)
            playButton()
            button("forward.end.fill", label: "player.queue.next", id: "playback.queue.next",
                   action: controls.next)
            button("list.bullet", label: "player.queue.title", id: "playback.queue.open", action: controls.openQueue)
        }
        .buttonStyle(.plain)
    }

    private func button(_ symbol: String, label: LocalizedStringKey, id: String, action: (() -> Void)?) -> some View {
        Button {
            action?()
            didInteract()
        } label: {
            Image(systemName: symbol)
                .font(.title3)
                .frame(width: 44, height: 48)
                .contentShape(Rectangle())
        }
        .disabled(action == nil)
        .opacity(action == nil ? 0.35 : 1)
        .accessibilityLabel(Text(label))
        .accessibilityIdentifier(id)
    }
}

struct NowPlayingListView: View {
    @ObservedObject var playback: FolderPlaybackSession
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Toggle(isOn: Binding(get: { playback.queue.shuffleEnabled }, set: playback.setShuffleEnabled)) {
                        Label("player.queue.shuffle", systemImage: "shuffle")
                    }
                    Button(action: playback.cycleRepeatMode) {
                        HStack {
                            Label("player.queue.repeat", systemImage: playback.queue.repeatMode.symbol)
                            Spacer()
                            Text(playback.queue.repeatMode.label)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .disabled(!playback.canChangeModes)

                Section {
                    ForEach(playback.queue.playbackOrder) { item in
                        row(item)
                    }
                    .onMove { offsets, destination in
                        playback.move(fromOffsets: offsets, toOffset: destination)
                    }
                    .moveDisabled(!playback.canEditQueue)
                    .deleteDisabled(!playback.canEditQueue)
                }
            }
            .navigationTitle("player.queue.title")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("player.queue.clear", role: .destructive, action: playback.clearQueue)
                        .disabled(!playback.canClearQueue || playback.queue.count == 0)
                }
                ToolbarItem(placement: .confirmationAction) {
                    HStack(spacing: 12) {
                        if playback.canEditQueue && playback.queue.count > 1 {
                            EditButton()
                        }
                        Button("action.done") { dismiss() }
                    }
                }
            }
            .overlay {
                if playback.isPreparing { ProgressView().allowsHitTesting(false) }
            }
            .alert("player.load_failed", isPresented: $playback.showsLoadError) {
                Button("action.ok", role: .cancel) {}
            }
        }
    }

    private func row(_ item: MediaPlaybackRequest) -> some View {
        let selected = item.id == playback.queue.current?.id
        return Button {
            playback.select(id: item.id)
        } label: {
            HStack(spacing: 12) {
                if selected {
                    Image(systemName: "speaker.wave.2.fill")
                        .accessibilityHidden(true)
                }
                Text(playback.title(for: item))
                    .lineLimit(2)
                Spacer()
                Text(Self.durationText(playback.rowDurations[item.id], fallback: item.totalDurationSeconds))
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            .foregroundStyle(selected ? AppTheme.accent : .primary)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .listRowBackground(selected ? AppTheme.accent.opacity(0.12) : nil)
        .swipeActions(edge: .trailing) {
            if playback.canEditQueue {
                Button("player.queue.remove", role: .destructive) { playback.remove(id: item.id) }
            }
        }
        .disabled(!playback.canEditQueue)
        .task { await playback.loadRowMetadata(for: item) }
    }

    private static func durationText(_ seconds: Int?, fallback: Double?) -> String {
        guard let total = seconds ?? fallback.flatMap({ Int(exactly: $0.rounded(.down)) }), total >= 0
        else { return "--:--" }
        let hours = total / 3_600
        let minutes = total % 3_600 / 60
        let seconds = total % 60
        return hours > 0
            ? String(format: "%d:%02d:%02d", hours, minutes, seconds)
            : String(format: "%02d:%02d", minutes, seconds)
    }
}
