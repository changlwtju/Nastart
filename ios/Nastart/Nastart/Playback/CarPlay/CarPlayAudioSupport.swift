import Foundation
import MediaPlayer
import NetworkMedia
#if canImport(CarPlay) && NASTART_CARPLAY_ENTITLED
import CarPlay
#endif

/// Batch 4 CarPlay readiness blockers. All four must clear before parked-car validation.
enum CarPlayReadinessBlocker: String, CaseIterable, Equatable, Sendable {
    case missingAppleAudioEntitlementApproval = "missing_apple_carplay_audio_approval"
    case missingAppIDCapability = "missing_app_id_carplay_audio_capability"
    case missingProvisioningProfile = "missing_provisioning_profile_carplay_audio"
    case missingSignedSceneConfiguration = "missing_carplay_scene_manifest_and_compile_flag"

    var humanDescription: String {
        switch self {
        case .missingAppleAudioEntitlementApproval:
            return "未获 Apple 官方 com.apple.developer.carplay-audio 权限批准"
        case .missingAppIDCapability:
            return "App ID 尚未启用 CarPlay Audio 能力"
        case .missingProvisioningProfile:
            return "签名描述文件（Provisioning Profile）未嵌入 com.apple.developer.carplay-audio"
        case .missingSignedSceneConfiguration:
            return "Info.plist 尚未配置 CarPlay 场景清单（CPTemplateApplicationSceneSessionRoleApplication）及成品签名校验"
        }
    }
}

struct CarPlayReadinessStatus: Equatable, Sendable {
    let isReadyForParkedCarValidation: Bool
    let blockers: [CarPlayReadinessBlocker]
    let infoPlistHasCarPlayScene: Bool
    let compileFlagEnabled: Bool
    let profileDeclaresCarPlayAudio: Bool
}

enum CarPlayEntitlementGate {
    static let requiredEntitlementKey = "com.apple.developer.carplay-audio"
    static let carPlaySceneRole = "CPTemplateApplicationSceneSessionRoleApplication"

    static var isCompileFlagEnabled: Bool {
        #if NASTART_CARPLAY_ENTITLED
        return true
        #else
        return false
        #endif
    }

    static func infoPlistDeclaresCarPlayScene(_ infoDictionary: [String: Any]) -> Bool {
        guard let manifest = infoDictionary["UIApplicationSceneManifest"] as? [String: Any],
              let configs = manifest["UISceneConfigurations"] as? [String: Any],
              let carPlayConfigs = configs[carPlaySceneRole] as? [[String: Any]] else {
            return false
        }
        return !carPlayConfigs.isEmpty
    }

    static func evaluateReadiness(
        infoDictionary: [String: Any] = Bundle.main.infoDictionary ?? [:],
        compileFlagEnabled: Bool = isCompileFlagEnabled,
        embeddedProfileText: String? = nil
    ) -> CarPlayReadinessStatus {
        let hasScene = infoPlistDeclaresCarPlayScene(infoDictionary)
        let profileText = embeddedProfileText ?? loadEmbeddedProfileText()
        let hasEntitlement = profileText?.contains(requiredEntitlementKey) == true

        var blockers: [CarPlayReadinessBlocker] = []
        if !hasEntitlement {
            blockers.append(.missingAppleAudioEntitlementApproval)
            blockers.append(.missingAppIDCapability)
            blockers.append(.missingProvisioningProfile)
        }
        if !compileFlagEnabled || !hasScene {
            blockers.append(.missingSignedSceneConfiguration)
        }
        return CarPlayReadinessStatus(
            isReadyForParkedCarValidation: blockers.isEmpty,
            blockers: blockers,
            infoPlistHasCarPlayScene: hasScene,
            compileFlagEnabled: compileFlagEnabled,
            profileDeclaresCarPlayAudio: hasEntitlement
        )
    }

    private static func loadEmbeddedProfileText() -> String? {
        guard let url = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"),
              let data = try? Data(contentsOf: url) else {
            return nil
        }
        return String(data: data, encoding: .isoLatin1)
    }
}

/// CarPlay v1 deliberately exposes ONLY Recent, Favorites, and Playlists plus Now Playing transport.
/// Account sign-in/settings and scrolling lyrics are omitted while driving.
enum CarPlaySectionKind: String, CaseIterable, Identifiable, Sendable {
    case recent
    case favorites
    case playlists

    var id: String { rawValue }

    var title: String {
        switch self {
        case .recent: return "最近播放"
        case .favorites: return "我喜欢"
        case .playlists: return "歌单"
        }
    }

    var systemImageName: String {
        switch self {
        case .recent: return "clock.arrow.circlepath"
        case .favorites: return "heart.fill"
        case .playlists: return "music.note.list"
        }
    }
}

struct CarPlayCatalogRow: Identifiable, Equatable, Sendable {
    let id: String
    let title: String
    let subtitle: String?
    let sourceLabel: String
}

struct CarPlayPlaylistRow: Identifiable, Equatable, Sendable {
    let id: String
    let title: String
    let trackCount: Int?
    let isReadOnly: Bool
}

struct CarPlayAudioCatalogSnapshot: Equatable, Sendable {
    let recentTracks: [CarPlayCatalogRow]
    let favoriteTracks: [CarPlayCatalogRow]
    let playlists: [CarPlayPlaylistRow]
}

/// Thin adapter connecting existing audio catalogs, recents, favorites, and queue playback
/// to Batch 4 CarPlay list templates + `CPNowPlayingTemplate`.
@MainActor
final class CarPlayAudioCatalogAdapter {
    static let supportedSections: [CarPlaySectionKind] = [.recent, .favorites, .playlists]

    static func makeSnapshot(
        audioStationStore: AudioStationStore? = nil,
        navidromeStore: NavidromeStore? = nil
    ) -> CarPlayAudioCatalogSnapshot {
        var recent: [CarPlayCatalogRow] = []
        var favorites: [CarPlayCatalogRow] = []
        var playlists: [CarPlayPlaylistRow] = []

        if let asStore = audioStationStore, asStore.session != nil {
            recent.append(contentsOf: asStore.recentSongs.map { song in
                CarPlayCatalogRow(
                    id: "as.recent.\(song.id)",
                    title: AudioDisplayText.display(song.title),
                    subtitle: song.displaySubtitle.isEmpty ? nil : AudioDisplayText.display(song.displaySubtitle),
                    sourceLabel: "Audio Station"
                )
            })
            favorites.append(contentsOf: asStore.favoriteSongs.map { song in
                CarPlayCatalogRow(
                    id: "as.fav.\(song.id)",
                    title: AudioDisplayText.display(song.title),
                    subtitle: song.displaySubtitle.isEmpty ? nil : AudioDisplayText.display(song.displaySubtitle),
                    sourceLabel: "Audio Station · 本机"
                )
            })
            playlists.append(contentsOf: asStore.playlists.map { pl in
                CarPlayPlaylistRow(
                    id: "as.pl.\(pl.id)",
                    title: AudioDisplayText.display(pl.displayName),
                    trackCount: asStore.cachedPlaylistSongs[pl.id]?.count,
                    isReadOnly: pl.isReadOnly
                )
            })
        }

        if let navStore = navidromeStore, navStore.session != nil {
            let navLabel = navStore.session?.displayServerType ?? "Navidrome"
            recent.append(contentsOf: navStore.recentSongs.map { song in
                CarPlayCatalogRow(
                    id: "nav.recent.\(song.id)",
                    title: AudioDisplayText.display(song.title),
                    subtitle: AudioDisplayText.display(song.displayArtist),
                    sourceLabel: navLabel
                )
            })
            favorites.append(contentsOf: navStore.favoriteSongs.map { song in
                CarPlayCatalogRow(
                    id: "nav.fav.\(song.id)",
                    title: AudioDisplayText.display(song.title),
                    subtitle: AudioDisplayText.display(song.displayArtist),
                    sourceLabel: "\(navLabel) · 服务端"
                )
            })
            playlists.append(contentsOf: navStore.playlists.map { pl in
                CarPlayPlaylistRow(
                    id: "nav.pl.\(pl.id)",
                    title: AudioDisplayText.display(pl.name),
                    trackCount: pl.songCount,
                    isReadOnly: !(navStore.session.map { pl.isEditable(by: $0.username) } ?? false)
                )
            })
        }

        return CarPlayAudioCatalogSnapshot(
            recentTracks: recent,
            favoriteTracks: favorites,
            playlists: playlists
        )
    }

    /// Reuses `AppPlaybackHost` + `FolderPlaybackSession` queue so basic transport
    /// (`play`, `pause`, `previous`, `next`) mirrors `MPRemoteCommandCenter` & `CPNowPlayingTemplate`.
    static func transportAvailability(for playbackHost: AppPlaybackHost?) -> (
        hasActiveAudio: Bool,
        canGoPrevious: Bool,
        canGoNext: Bool
    ) {
        guard let folder = playbackHost?.folder,
              folder.active?.request.isAudioOnly == true else {
            return (false, false, false)
        }
        return (true, folder.canGoPrevious, folder.canGoNext)
    }
}

#if canImport(CarPlay) && NASTART_CARPLAY_ENTITLED
@MainActor
final class NastartCarPlaySceneDelegate: UIResponder, CPTemplateApplicationSceneDelegate {
    private var interfaceController: CPInterfaceController?

    func templateApplicationScene(
        _ templateApplicationScene: CPTemplateApplicationScene,
        didConnect interfaceController: CPInterfaceController
    ) {
        self.interfaceController = interfaceController
        let status = CarPlayEntitlementGate.evaluateReadiness()
        guard status.isReadyForParkedCarValidation else {
            let blockerSummary = status.blockers.map(\.rawValue).joined(separator: ",")
            DiagnosticLogStore.shared.record(
                .error,
                categoryKey: "diagnostics.category.media",
                messageKey: "diagnostics.carplay.entitlement_blocked",
                details: ["blockers": blockerSummary]
            )
            return
        }
        let sections = CarPlayAudioCatalogAdapter.supportedSections.map { section -> CPListTemplate in
            CPListTemplate(title: section.title, sections: [])
        }
        let tabBar = CPTabBarTemplate(templates: sections)
        interfaceController.setRootTemplate(tabBar, animated: true, completion: nil)
    }

    func templateApplicationScene(
        _ templateApplicationScene: CPTemplateApplicationScene,
        didDisconnectInterfaceController interfaceController: CPInterfaceController
    ) {
        self.interfaceController = nil
    }
}
#endif
