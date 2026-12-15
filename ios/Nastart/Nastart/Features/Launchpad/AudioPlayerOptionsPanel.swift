import NetworkMedia
import SwiftUI

struct AudioPlayerPanelAppearance: ViewModifier {
    static let background = Color(red: 0.12, green: 0.115, blue: 0.11)
    static let row = Color(red: 0.17, green: 0.16, blue: 0.15)

    func body(content: Content) -> some View {
        let panel = content.background(Self.background.ignoresSafeArea())
        if #available(iOS 16.4, *) {
            panel.presentationBackground(Self.background)
        } else {
            panel
        }
    }
}

struct AudioPlayerOptionsPanel: View {
    @ObservedObject var session: AudioPlaybackSession
    let format: String
    var trackActions: AudioPlaybackSongActions? = nil
    var initialShowingPlaylistPicker = false
    var lyricsVisible: Binding<Bool>?
    var onFavoriteChanged: ((Bool) -> Void)? = nil
    let openOutput: () -> Void
    let close: () -> Void
    let jump: (Double) -> Void
    @ObservedObject private var sleepTimer = PlaybackSleepTimer.shared
    @State private var isFavorite = false
    @State private var favoriteError: String?
    @State private var showingPlaylistPicker = false
    @State private var playlists: [AudioEditablePlaylistOption] = []
    @State private var loadingPlaylists = false
    @State private var writeStatus: String?
    @State private var writingPlaylistID: String?
    @State private var newPlaylistName = ""
    @State private var isCreatingPlaylist = false
    @State private var pendingCreatedPlaylist: AudioEditablePlaylistOption?

    init(
        session: AudioPlaybackSession,
        format: String,
        trackActions: AudioPlaybackSongActions? = nil,
        initialShowingPlaylistPicker: Bool = false,
        lyricsVisible: Binding<Bool>? = nil,
        onFavoriteChanged: ((Bool) -> Void)? = nil,
        openOutput: @escaping () -> Void,
        close: @escaping () -> Void,
        jump: @escaping (Double) -> Void
    ) {
        self.session = session
        self.format = format
        self.trackActions = trackActions
        self.initialShowingPlaylistPicker = initialShowingPlaylistPicker
        self.lyricsVisible = lyricsVisible
        self.onFavoriteChanged = onFavoriteChanged
        self.openOutput = openOutput
        self.close = close
        self.jump = jump
        _showingPlaylistPicker = State(initialValue: initialShowingPlaylistPicker && trackActions?.supportsPlaylists == true)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(showingPlaylistPicker ? "加入歌单" : NSLocalizedString("player.more_controls", comment: ""))
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 12)
                if showingPlaylistPicker {
                    Button("返回") {
                        showingPlaylistPicker = false
                        writeStatus = nil
                    }
                    .padding(.horizontal, 8)
                }
                Button(action: close) {
                    Image(systemName: "xmark")
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("action.done"))
                .accessibilityIdentifier("audio.player.more.close")
            }
            .padding(.leading, 20)
            .padding(.trailing, 10)
            .padding(.top, 10)

            if showingPlaylistPicker, let trackActions {
                playlistPickerList(trackActions: trackActions)
            } else {
                optionsList
            }
        }
        .onAppear {
            isFavorite = trackActions?.isFavorite() ?? false
            if showingPlaylistPicker, playlists.isEmpty, let trackActions, trackActions.supportsPlaylists {
                Task {
                    loadingPlaylists = true
                    playlists = await trackActions.loadEditablePlaylists()
                    loadingPlaylists = false
                }
            }
        }
    }

    private var optionsList: some View {
        List {
            if let trackActions {
                Section {
                    Button {
                        Task {
                            favoriteError = nil
                            let outcome = await trackActions.toggleFavorite()
                            isFavorite = outcome.liked
                            onFavoriteChanged?(outcome.liked)
                            favoriteError = outcome.error
                        }
                    } label: {
                        Label(
                            trackActions.favoriteTitle(isFavorite),
                            systemImage: isFavorite ? "heart.fill" : "heart"
                        )
                        .foregroundStyle(isFavorite ? AppTheme.accent : .white)
                    }
                    .accessibilityIdentifier("audio.player.more.favorite")

                    if trackActions.supportsPlaylists {
                        Button {
                            writeStatus = nil
                            showingPlaylistPicker = true
                            Task {
                                loadingPlaylists = true
                                playlists = await trackActions.loadEditablePlaylists()
                                loadingPlaylists = false
                            }
                        } label: {
                            Label("加入歌单…", systemImage: "text.badge.plus")
                        }
                        .accessibilityIdentifier("audio.player.more.add_to_playlist")
                    }
                    if let favoriteError {
                        Text(favoriteError)
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }
                } header: {
                    Text("曲目操作 · \(trackActions.sourceLabel)")
                } footer: {
                    Text(trackActions.favoriteDisclosure)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                .listRowBackground(AudioPlayerPanelAppearance.row)
            }

            Section {
                Button(action: openOutput) { Label("audio.player.output", systemImage: "airplay.audio") }
                    .accessibilityIdentifier("audio.player.more.output")
                Button { jump(-15); close() } label: { Label("player.seek_backward", systemImage: "gobackward.15") }
                    .disabled(!session.isSeekable)
                Button { jump(15); close() } label: { Label("player.seek_forward", systemImage: "goforward.15") }
                    .disabled(!session.isSeekable)
                Text(format).foregroundStyle(.secondary)
            }
            .listRowBackground(AudioPlayerPanelAppearance.row)

            if let lyricsVisible {
                Section("audio.player.lyrics") {
                    Button {
                        lyricsVisible.wrappedValue.toggle()
                    } label: {
                        HStack {
                            Label("audio.player.lyrics", systemImage: "quote.bubble")
                            Spacer(minLength: 8)
                            if lyricsVisible.wrappedValue {
                                Image(systemName: "checkmark").foregroundStyle(AppTheme.accent)
                                    .accessibilityHidden(true)
                            }
                        }
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                    }
                    .accessibilityAddTraits(lyricsVisible.wrappedValue ? .isSelected : [])
                    .accessibilityIdentifier("audio.player.more.lyrics")
                }
                .listRowBackground(AudioPlayerPanelAppearance.row)
            }

            Section("audio.player.speed") {
                ForEach(PlaybackControlDesign.rates.map(Double.init), id: \.self) { rate in
                    Button {
                        session.setPlaybackRate(rate)
                    } label: {
                        HStack {
                            Text("\(rate.formatted())×")
                            Spacer()
                            if session.playbackRate == rate {
                                Image(systemName: "checkmark").foregroundStyle(AppTheme.accent)
                            }
                        }
                    }
                    .accessibilityAddTraits(session.playbackRate == rate ? .isSelected : [])
                }
            }
            .listRowBackground(AudioPlayerPanelAppearance.row)

            Section {
                SleepTimerMenuItems(sleepTimer: sleepTimer)
            } header: {
                Text("player.sleep_timer")
            }
            .listRowBackground(AudioPlayerPanelAppearance.row)
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .tint(.white)
    }

    private func playlistPickerList(trackActions: AudioPlaybackSongActions) -> some View {
        List {
            if let writeStatus {
                Section {
                    Text(writeStatus)
                        .font(.subheadline)
                        .foregroundStyle(.white)
                        .accessibilityIdentifier("audio.player.playlist.status")
                }
                .listRowBackground(AudioPlayerPanelAppearance.row)
            }

            if !trackActions.canEditPlaylists() {
                Section {
                    Text("当前账号缺少可写歌单权限（只读）或授权已切换，无法写入歌单。")
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier("audio.player.playlist.readonly")
                }
                .listRowBackground(AudioPlayerPanelAppearance.row)
            } else {
                if let createAndAdd = trackActions.createAndAddToPlaylist {
                    Section("＋ 新建歌单并加入") {
                        HStack(spacing: 10) {
                            TextField("输入新歌单名称", text: $newPlaylistName)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .accessibilityIdentifier("audio.player.playlist.create_name")
                            Button {
                                Task {
                                    isCreatingPlaylist = true
                                    let targetName = newPlaylistName.trimmingCharacters(in: .whitespacesAndNewlines)
                                    let outcome = await createAndAdd(targetName, pendingCreatedPlaylist)
                                    isCreatingPlaylist = false
                                    switch outcome {
                                    case .added(let playlist, let count):
                                        pendingCreatedPlaylist = nil
                                        newPlaylistName = ""
                                        if !playlists.contains(where: { $0.id == playlist.id }) {
                                            playlists.insert(playlist, at: 0)
                                        }
                                        writeStatus = AudioPlaylistWriteFeedback.added(playlistName: playlist.name, trackCount: count).message
                                    case .createdNeedsAddRetry(let playlist, let reason):
                                        pendingCreatedPlaylist = playlist
                                        if !playlists.contains(where: { $0.id == playlist.id }) {
                                            playlists.insert(playlist, at: 0)
                                        }
                                        writeStatus = "已创建歌单「\(playlist.name)」，但加入当前歌曲失败：\(reason)。可点击下方按钮仅重试加歌。"
                                    case .readOnly:
                                        pendingCreatedPlaylist = nil
                                        writeStatus = AudioPlaylistWriteFeedback.readOnly.message
                                    case .accountChanged:
                                        pendingCreatedPlaylist = nil
                                        writeStatus = AudioPlaylistWriteFeedback.accountChanged.message
                                    case .failed(let detail):
                                        writeStatus = detail
                                    }
                                }
                            } label: {
                                if isCreatingPlaylist {
                                    ProgressView()
                                } else {
                                    Text("创建并加入")
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(AppTheme.accent)
                                }
                            }
                            .disabled(isCreatingPlaylist || writingPlaylistID != nil
                                || newPlaylistName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                            .accessibilityIdentifier("audio.player.playlist.create_submit")
                        }
                        if let pendingCreatedPlaylist {
                            Button {
                                Task {
                                    isCreatingPlaylist = true
                                    let outcome = await createAndAdd(pendingCreatedPlaylist.name, pendingCreatedPlaylist)
                                    isCreatingPlaylist = false
                                    switch outcome {
                                    case .added(let playlist, let count):
                                        self.pendingCreatedPlaylist = nil
                                        writeStatus = AudioPlaylistWriteFeedback.added(playlistName: playlist.name, trackCount: count).message
                                    case .createdNeedsAddRetry(_, let reason):
                                        writeStatus = "仅重试加入「\(pendingCreatedPlaylist.name)」仍失败：\(reason)"
                                    case .readOnly:
                                        self.pendingCreatedPlaylist = nil
                                        writeStatus = AudioPlaylistWriteFeedback.readOnly.message
                                    case .accountChanged:
                                        self.pendingCreatedPlaylist = nil
                                        writeStatus = AudioPlaylistWriteFeedback.accountChanged.message
                                    case .failed(let reason):
                                        writeStatus = reason
                                    }
                                }
                            } label: {
                                Label("仅重试加入「\(pendingCreatedPlaylist.name)」（不重复建表）", systemImage: "arrow.clockwise")
                                    .foregroundStyle(.orange)
                            }
                            .disabled(isCreatingPlaylist || writingPlaylistID != nil)
                            .accessibilityIdentifier("audio.player.playlist.retry_add")
                        }
                    }
                    .listRowBackground(AudioPlayerPanelAppearance.row)
                }

                if loadingPlaylists {
                    Section {
                        HStack(spacing: 12) {
                            ProgressView()
                            Text("正在读取可编辑歌单…")
                        }
                    }
                    .listRowBackground(AudioPlayerPanelAppearance.row)
                } else if playlists.isEmpty {
                    Section {
                        Text("暂无可编辑的普通歌单（系统预设或智能歌单不可直接写入，可在上方新建）")
                            .foregroundStyle(.secondary)
                            .accessibilityIdentifier("audio.player.playlist.empty")
                    }
                    .listRowBackground(AudioPlayerPanelAppearance.row)
                } else {
                    Section("选择目标歌单") {
                        ForEach(playlists) { playlist in
                            Button {
                                Task {
                                    writingPlaylistID = playlist.id
                                    let result = await trackActions.addToPlaylist(playlist)
                                    writingPlaylistID = nil
                                    writeStatus = result.message
                                }
                            } label: {
                                HStack {
                                    Label(AudioDisplayText.preferred(playlist.name), systemImage: "music.note.list")
                                    Spacer()
                                    if writingPlaylistID == playlist.id {
                                        ProgressView()
                                    }
                                }
                            }
                            .disabled(writingPlaylistID != nil || isCreatingPlaylist)
                            .accessibilityIdentifier("audio.player.playlist.target." + playlist.id)
                        }
                    }
                    .listRowBackground(AudioPlayerPanelAppearance.row)
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .tint(.white)
    }
}

struct SleepTimerMenuItems: View {
    @ObservedObject var sleepTimer: PlaybackSleepTimer

    var body: some View {
        Button {
            sleepTimer.select(.off)
        } label: {
            if sleepTimer.mode == .off {
                Label("player.sleep_timer.off", systemImage: "checkmark")
            } else {
                Text("player.sleep_timer.off")
            }
        }
        .accessibilityAddTraits(sleepTimer.mode == .off ? .isSelected : [])
        .accessibilityIdentifier("audio.player.timer.off")
        Button {
            sleepTimer.select(.afterCurrentItem)
        } label: {
            if sleepTimer.mode == .afterCurrentItem {
                Label("player.sleep_timer.after_current", systemImage: "checkmark")
            } else {
                Text("player.sleep_timer.after_current")
            }
        }
        .accessibilityAddTraits(sleepTimer.mode == .afterCurrentItem ? .isSelected : [])
        .accessibilityIdentifier("audio.player.timer.after-current")
        ForEach(SleepTimerMode.presetMinutes, id: \.self) { minutes in
            Button {
                sleepTimer.select(.minutes(minutes))
            } label: {
                let title = String.localizedStringWithFormat(
                    NSLocalizedString("player.sleep_timer.minutes", comment: ""),
                    minutes
                )
                if sleepTimer.mode == .minutes(minutes) {
                    Label(title, systemImage: "checkmark")
                } else {
                    Text(title)
                }
            }
            .accessibilityAddTraits(sleepTimer.mode == .minutes(minutes) ? .isSelected : [])
            .accessibilityIdentifier("audio.player.timer.\(minutes)")
        }
    }
}
