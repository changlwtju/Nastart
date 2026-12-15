import SwiftUI
import NetworkMedia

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
    var alignsToCurrent = false
    var close: (() -> Void)?
    @Environment(\.dismiss) private var dismiss
    @State private var isEditing = false
    @Namespace private var queueCoordinates

    var body: some View {
        if alignsToCurrent {
            VStack(spacing: 0) {
                audioHeader
                GeometryReader { viewport in
                    queueList(durationTrailing: viewport.size.width - 66)
                        .listStyle(.plain)
                        .scrollContentBackground(.hidden)
                        .environment(\.editMode, .constant(isEditing ? .active : .inactive))
                }
            }
            .background(AudioPlayerPanelAppearance.background)
            .foregroundStyle(.white)
            .tint(AppTheme.accent)
        } else {
            NavigationStack {
                queueList(durationTrailing: nil)
                    .navigationTitle("player.queue.title")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) { clearButton }
                        ToolbarItem(placement: .confirmationAction) {
                            HStack(spacing: 12) {
                                if canReorder { EditButton() }
                                MediaNavigationActionButton(Text("action.done"), action: closeQueue)
                                    .accessibilityIdentifier("audio.player.queue.close")
                            }
                        }
                    }
            }
        }
    }

    private var canReorder: Bool { playback.canEditQueue && playback.queue.count > 1 }

    private var clearButton: some View {
        Button("player.queue.clear", role: .destructive, action: playback.clearQueue)
            .disabled(!playback.canClearQueue || playback.queue.count == 0)
    }

    private func closeQueue() {
        if let close { close() } else { dismiss() }
    }

    private var editTitle: LocalizedStringKey { isEditing ? "action.done" : "action.edit" }

    private var audioHeader: some View {
        HStack(spacing: 12) {
            clearButton
                .foregroundStyle(.white.opacity(0.7))
                .font(.subheadline)
                .frame(minHeight: 44)
            Text("player.queue.title")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
                .frame(maxWidth: .infinity)
            if canReorder {
                Button {
                    isEditing.toggle()
                } label: {
                    ZStack {
                        Text("action.edit").hidden()
                        Text("action.done").hidden()
                        Text(editTitle)
                    }
                    .font(.subheadline.weight(.semibold))
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
                }
                .foregroundStyle(.white)
                .accessibilityLabel(Text(editTitle))
                .accessibilityIdentifier("audio.player.queue.edit")
            }
            Button(action: closeQueue) {
                Image(systemName: "xmark")
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel(Text("action.done"))
            .accessibilityIdentifier("audio.player.queue.close")
        }
        .buttonStyle(.plain)
        .padding(.leading, 16)
        .padding(.trailing, 8)
        .padding(.top, 10)
    }

    private func queueList(durationTrailing: CGFloat?) -> some View {
        ScrollViewReader { proxy in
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
                .listRowBackground(alignsToCurrent ? AudioPlayerPanelAppearance.row : nil)
                .disabled(!playback.canChangeModes)

                Section {
                    ForEach(playback.queue.playbackOrder) { item in
                        row(item, durationTrailing: durationTrailing)
                            .id(item.id)
                    }
                    .onMove { offsets, destination in
                        playback.move(fromOffsets: offsets, toOffset: destination)
                    }
                    .moveDisabled(!playback.canEditQueue)
                    .deleteDisabled(!playback.canEditQueue)
                }
            }
            .coordinateSpace(name: queueCoordinates)
            .task {
                guard alignsToCurrent, let current = playback.queue.current?.id else { return }
                await Task.yield()
                if !Task.isCancelled { proxy.scrollTo(current, anchor: .center) }
            }
            .accessibilityIdentifier("audio.player.queue")
            .overlay {
                if playback.isPreparing { ProgressView().allowsHitTesting(false) }
            }
            .alert("player.load_failed", isPresented: $playback.showsLoadError) {
                Button("action.ok", role: .cancel) {}
            }
        }
    }

    private func row(_ item: MediaPlaybackRequest, durationTrailing: CGFloat?) -> some View {
        let selected = item.id == playback.queue.current?.id
        let duration = Self.durationText(playback.rowDurations[item.id], fallback: item.totalDurationSeconds)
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
                if durationTrailing == nil {
                    durationLabel(duration)
                }
            }
            .foregroundStyle(selected ? AppTheme.accent : .primary)
            .padding(.trailing, durationTrailing == nil ? 0 : 104)
            .frame(maxWidth: .infinity, minHeight: alignsToCurrent ? 30 : nil, alignment: .leading)
            .overlay(alignment: .leading) {
                if let durationTrailing {
                    GeometryReader { row in
                        // List inserts its own reorder handle, changing the label's proposal in edit mode.
                        // Align the time to the visible list instead of that changing proposal.
                        durationLabel(duration)
                            .frame(width: max(0, durationTrailing - row.frame(in: .named(queueCoordinates)).minX),
                                   height: row.size.height, alignment: .trailing)
                    }
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityValue(Text(alignsToCurrent ? duration : ""))
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier(selected ? "playback.queue.current" : "playback.queue.item")
        .listRowBackground(selected ? AppTheme.accent.opacity(0.12)
                           : (alignsToCurrent ? AudioPlayerPanelAppearance.row : nil))
        .swipeActions(edge: .trailing) {
            if playback.canEditQueue {
                Button("player.queue.remove", role: .destructive) { playback.remove(id: item.id) }
            }
        }
        .disabled(!playback.canEditQueue)
        .task { await playback.loadRowMetadata(for: item) }
    }

    private func durationLabel(_ duration: String) -> some View {
        Text(duration)
            .font(.subheadline.monospacedDigit())
            .foregroundStyle(.secondary)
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
