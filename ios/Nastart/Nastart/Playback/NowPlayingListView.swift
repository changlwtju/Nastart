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

struct FolderTransportRow<PlaybackButtons: View>: View {
    enum Layout { case inline, stacked }

    let controls: FolderTransportControls
    var didInteract: () -> Void = {}
    let layout: Layout
    @ViewBuilder let playbackButtons: () -> PlaybackButtons

    var body: some View {
        Group {
            switch layout {
            case .inline:
                HStack(spacing: 6) {
                    repeatButton
                    previousButton
                    playbackButtons()
                    nextButton
                    queueButton
                }
            case .stacked:
                VStack(spacing: 4) {
                    playbackButtons()
                    HStack(spacing: AppTheme.controlSpacing) {
                        repeatButton
                        previousButton
                        nextButton
                        queueButton
                    }
                }
            }
        }
        .fixedSize(horizontal: true, vertical: false)
    }

    private var repeatButton: some View {
        button(controls.repeatMode.symbol, label: "player.queue.repeat", id: "playback.queue.repeat",
               action: controls.cycleRepeat)
            .foregroundStyle(controls.repeatMode == .off ? .white.opacity(0.45) : AppTheme.accent)
            .accessibilityValue(Text(controls.repeatMode.label))
    }

    private var previousButton: some View {
        button("backward.end.fill", label: "player.queue.previous", id: "playback.queue.previous", action: controls.previous)
    }

    private var nextButton: some View {
        button("forward.end.fill", label: "player.queue.next", id: "playback.queue.next", action: controls.next)
    }

    private var queueButton: some View {
        button("list.bullet", label: "player.queue.title", id: "playback.queue.open", action: controls.openQueue)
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
        .buttonStyle(.plain)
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
    @State private var editMode: EditMode = .inactive

    var body: some View {
        Group {
            if alignsToCurrent {
                audioQueue
            } else {
                NavigationStack {
                    queueList(durationTrailing: nil)
                        .navigationTitle("player.queue.title")
                        .navigationBarTitleDisplayMode(.inline)
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) {
                                queueCloseButton
                            }
                            ToolbarItemGroup(placement: .navigationBarTrailing) {
                                clearButton
                                if canEnterEdit || editMode.isEditing { EditButton() }
                            }
                        }
                }
            }
        }
        .environment(\.editMode, $editMode)
        .accessibilityAction(.escape) { closeQueue() }
    }

    private var audioQueue: some View {
        VStack(spacing: 0) {
            audioHeader
            GeometryReader { viewport in
                queueList(durationTrailing: viewport.frame(in: .global).maxX - 66)
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
            }
        }
        .background(AudioPlayerPanelAppearance.background)
        .foregroundStyle(.white)
        .tint(AppTheme.accent)
    }

    private var canEnterEdit: Bool { playback.canEditQueue && playback.queue.count > 0 }

    private var clearButton: some View {
        Button("player.queue.clear", role: .destructive, action: playback.clearQueue)
            .disabled(!playback.canClearQueue || playback.queue.count == 0)
    }

    private func closeQueue() {
        if let close { close() } else { dismiss() }
    }

    private var editTitle: LocalizedStringKey { editMode.isEditing ? "action.done" : "action.edit" }

    private var queueCloseButton: some View {
        MediaNavigationActionButton(Text("action.close"), action: closeQueue)
            .keyboardShortcut(.cancelAction)
            .accessibilityIdentifier("audio.player.queue.close")
    }

    private var audioHeader: some View {
        HStack(spacing: 12) {
            queueCloseButton
            Text("player.queue.title")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
                .frame(maxWidth: .infinity)
            if canEnterEdit || editMode.isEditing {
                Button {
                    editMode = editMode.isEditing ? .inactive : .active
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
            clearButton
                .foregroundStyle(.white.opacity(0.7))
                .font(.subheadline)
                .frame(minHeight: 44)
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
                        QueueTrackRow(
                            playback: playback,
                            item: item,
                            isEditing: editMode.isEditing,
                            durationTrailing: durationTrailing
                        )
                        .id(item.id)
                    }
                    .onMove { offsets, destination in
                        playback.move(fromOffsets: offsets, toOffset: destination)
                    }
                    .moveDisabled(!playback.canEditQueue || playback.queue.count < 2)
                }
            }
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
}

/// Keep native List row edges from accumulating fractional heights when a
/// track title takes two lines while the reorder control is present.
private struct QueueTrackHeightLayout: Layout {
    let alignsHeight: Bool

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let content = subviews.first else { return .zero }
        let size = content.sizeThatFits(ProposedViewSize(width: proposal.width, height: nil))
        return CGSize(width: size.width, height: alignsHeight ? size.height.rounded(.up) : size.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(
            at: CGPoint(x: bounds.midX, y: bounds.midY),
            anchor: .center,
            proposal: ProposedViewSize(width: bounds.width, height: nil)
        )
    }
}

private struct QueueTrackRow: View {
    let playback: FolderPlaybackSession
    let item: MediaPlaybackRequest
    let isEditing: Bool
    let durationTrailing: CGFloat?
    @State private var durationInset: CGFloat = 0

    var body: some View {
        let selected = item.id == playback.queue.current?.id
        let title = playback.title(for: item)
        let duration = Self.durationText(playback.rowDurations[item.id], fallback: item.totalDurationSeconds)
        Group {
            if durationTrailing != nil {
                QueueTrackHeightLayout(alignsHeight: isEditing) {
                    contents(title: title, duration: duration, selected: selected)
                }
            } else {
                contents(title: title, duration: duration, selected: selected)
            }
        }
        .padding(.trailing, durationInset)
        // List hosts the reorder handle separately. Measure the gap in window
        // coordinates and convert it back to row points for the sheet's scale.
        .onGeometryChange(for: CGFloat.self) { row in
            guard let durationTrailing else { return 0 }
            let windowFrame = row.frame(in: .global)
            guard windowFrame.width > 0 else { return 0 }
            return max(0, windowFrame.maxX - durationTrailing) * row.size.width / windowFrame.width
        } action: { inset in
            durationInset = inset
        }
        .buttonStyle(.plain)
        .listRowBackground(selected ? AppTheme.accent.opacity(0.12)
                           : (durationTrailing != nil ? AudioPlayerPanelAppearance.row : nil))
        .swipeActions(edge: .trailing) {
            if playback.canEditQueue {
                Button("player.queue.remove", role: .destructive) { playback.remove(id: item.id) }
            }
        }
        .disabled(!playback.canEditQueue)
        .task { await playback.loadRowMetadata(for: item) }
    }

    private func contents(title: String, duration: String, selected: Bool) -> some View {
        HStack(spacing: 4) {
            if isEditing {
                Button(role: .destructive, action: { playback.remove(id: item.id) }) {
                    Image(systemName: "minus.circle.fill")
                        .font(.title3)
                        .foregroundStyle(.red)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel(Text(String.localizedStringWithFormat(
                    NSLocalizedString("player.queue.remove.item", comment: "Remove a track from the queue"), title
                )))
                .accessibilityIdentifier("playback.queue.remove")
            }
            Button {
                playback.select(id: item.id)
            } label: {
                HStack(spacing: 12) {
                    if selected {
                        Image(systemName: "speaker.wave.2.fill")
                            .accessibilityHidden(true)
                    }
                    Text(title)
                        .lineLimit(2)
                    Spacer()
                    if durationTrailing == nil {
                        durationLabel(duration)
                    }
                }
                .foregroundStyle(selected ? AppTheme.accent : .primary)
                .frame(maxWidth: .infinity, minHeight: titleMinimumHeight, alignment: .leading)
                .contentShape(Rectangle())
            }
            .accessibilityAddTraits(selected ? .isSelected : [])
            .accessibilityIdentifier(selected ? "playback.queue.current" : "playback.queue.item")
            if durationTrailing != nil {
                Spacer(minLength: 0)
                    .frame(width: 4)
                    .accessibilityHidden(true)
                durationLabel(duration)
                    .fixedSize()
                    .accessibilityIdentifier("playback.queue.duration")
            }
        }
    }

    private var titleMinimumHeight: CGFloat? {
        guard durationTrailing != nil else { return nil }
        return isEditing ? 44 : 30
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
