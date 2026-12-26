import Foundation

/// Source specification for a live Hero background preview (`-trailer` or bounded
/// Wi-Fi movie highlight clip).
public struct MediaLivePreviewSource: Equatable, Sendable {
  public enum Kind: Equatable, Sendable {
    case trailer
    case highlightClip
  }

  public let url: URL
  public let kind: Kind
  /// When set, playback loops cleanly inside a bounded `[origin, origin + clipDuration]`
  /// window instead of streaming the full feature film.
  public let clipDuration: TimeInterval?

  public init(url: URL, kind: Kind = .trailer, clipDuration: TimeInterval? = nil) {
    self.url = url
    self.kind = kind
    self.clipDuration = clipDuration
  }

  /// Standard offset (~18%, clamped to [30s, 900s]) inside a feature film so
  /// highlight previews skip opening logos and credits.
  public static func highlightStartSeconds(forDuration seconds: Double) -> Double? {
    guard seconds.isFinite, seconds >= 120 else { return nil }
    return min(seconds * 0.65, max(30, min(900, seconds * 0.18)))
  }
}

#if os(iOS) || os(tvOS)
  import AVFoundation
  import Network
  import SwiftUI
  import UIKit

  /// Tracks whether the active network is an unmetered Wi-Fi or wired link so
  /// movie highlight clip previews never stream over cellular data.
  @MainActor
  public final class MediaLiveNetworkPolicy: ObservableObject {
    public static let shared = MediaLiveNetworkPolicy()
    @Published public private(set) var allowsClipPreview: Bool = true
    private let monitor = NWPathMonitor()

    private init() {
      monitor.pathUpdateHandler = { [weak self] path in
        let unmetered = !path.isExpensive
          && !path.isConstrained
          && (path.usesInterfaceType(.wifi) || path.usesInterfaceType(.wiredEthernet))
          && path.status == .satisfied
        Task { @MainActor [weak self] in
          self?.allowsClipPreview = unmetered
        }
      }
      monitor.start(queue: DispatchQueue(label: "com.nastart.live-preview-network", qos: .utility))
    }
  }

  @MainActor
  private final class LiveTrailerController: ObservableObject {
    @Published var isReady = false
    private(set) var player: AVPlayer?
    private var looper: AVPlayerLooper?
    private var statusObservation: NSKeyValueObservation?
    private var timeObserver: Any?
    private var endObserver: NSObjectProtocol?
    private var clipOrigin: CMTime?
    private var startTask: Task<Void, Never>?
    private var currentSource: MediaLivePreviewSource?

    deinit {
      startTask?.cancel()
      statusObservation?.invalidate()
      looper?.disableLooping()
      if let endObserver { NotificationCenter.default.removeObserver(endObserver) }
      if let player, let timeObserver { player.removeTimeObserver(timeObserver) }
      playerCleanup(player)
    }

    nonisolated private func playerCleanup(_ player: AVPlayer?) {
      guard let player else { return }
      Task { @MainActor in
        player.pause()
        player.replaceCurrentItem(with: nil)
      }
    }

    func sync(source: MediaLivePreviewSource?, enabled: Bool, paused: Bool, muted: Bool) {
      guard enabled, !paused, let source else {
        stop()
        return
      }
      if source == currentSource, let player {
        player.isMuted = muted
        if player.timeControlStatus == .paused {
          player.play()
        }
        return
      }

      stop()
      currentSource = source
      startTask = Task { [weak self] in
        try? await Task.sleep(nanoseconds: 300_000_000)
        guard !Task.isCancelled, let self, self.currentSource == source else { return }
        let asset = AVURLAsset(url: source.url)
        let item = AVPlayerItem(asset: asset)

        if let clipDuration = source.clipDuration, clipDuration > 1 {
          item.preferredForwardBufferDuration = 4.0
          let clipPlayer = AVPlayer(playerItem: item)
          clipPlayer.isMuted = muted
          clipPlayer.allowsExternalPlayback = false
          clipPlayer.preventsDisplaySleepDuringVideoPlayback = false

          self.statusObservation = clipPlayer.observe(\.currentItem?.status, options: [.initial, .new]) {
            [weak self] activePlayer, _ in
            Task { @MainActor [weak self] in
              guard let self, self.player === activePlayer else { return }
              switch activePlayer.currentItem?.status {
              case .readyToPlay:
                if self.clipOrigin == nil {
                  let start = activePlayer.currentTime()
                  self.clipOrigin = start.isValid && start.isNumeric ? start : .zero
                }
                self.isReady = true
              case .failed:
                self.stop()
              default:
                break
              }
            }
          }

          let interval = CMTime(seconds: 0.5, preferredTimescale: 600)
          self.timeObserver = clipPlayer.addPeriodicTimeObserver(forInterval: interval, queue: .main) {
            [weak self, weak clipPlayer] current in
            Task { @MainActor [weak self, weak clipPlayer] in
              guard let self, let clipPlayer, self.player === clipPlayer,
                    let origin = self.clipOrigin else { return }
              let elapsed = CMTimeGetSeconds(current) - CMTimeGetSeconds(origin)
              if elapsed >= clipDuration || !elapsed.isFinite {
                clipPlayer.seek(to: origin, toleranceBefore: .zero, toleranceAfter: .zero)
                if clipPlayer.timeControlStatus == .paused {
                  clipPlayer.play()
                }
              }
            }
          }
          self.endObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: item,
            queue: .main
          ) { [weak self, weak clipPlayer] _ in
            Task { @MainActor [weak self, weak clipPlayer] in
              guard let self, let clipPlayer, self.player === clipPlayer else { return }
              let origin = self.clipOrigin ?? .zero
              clipPlayer.seek(to: origin, toleranceBefore: .zero, toleranceAfter: .zero)
              clipPlayer.play()
            }
          }
          self.player = clipPlayer
          self.objectWillChange.send()
          clipPlayer.play()
        } else {
          item.preferredForwardBufferDuration = 1.5
          let queue = AVQueuePlayer()
          queue.isMuted = muted
          queue.allowsExternalPlayback = false
          queue.preventsDisplaySleepDuringVideoPlayback = false
          queue.actionAtItemEnd = .none

          let looper = AVPlayerLooper(player: queue, templateItem: item)
          self.statusObservation = queue.observe(\.currentItem?.status, options: [.initial, .new]) {
            [weak self] qPlayer, _ in
            Task { @MainActor [weak self] in
              guard let self, self.player === qPlayer else { return }
              switch qPlayer.currentItem?.status {
              case .readyToPlay:
                self.isReady = true
              case .failed:
                self.stop()
              default:
                break
              }
            }
          }
          self.looper = looper
          self.player = queue
          self.objectWillChange.send()
          queue.play()
        }
      }
    }

    func stop() {
      startTask?.cancel()
      startTask = nil
      statusObservation?.invalidate()
      statusObservation = nil
      if let endObserver {
        NotificationCenter.default.removeObserver(endObserver)
        self.endObserver = nil
      }
      if let player, let timeObserver {
        player.removeTimeObserver(timeObserver)
        self.timeObserver = nil
      }
      clipOrigin = nil
      looper?.disableLooping()
      looper = nil
      player?.pause()
      player?.replaceCurrentItem(with: nil)
      player = nil
      currentSource = nil
      if isReady {
        isReady = false
      }
    }
  }

  private final class LiveTrailerHostView: UIView {
    override class var layerClass: AnyClass { AVPlayerLayer.self }
    var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
  }

  private struct LiveTrailerLayerView: UIViewRepresentable {
    let player: AVPlayer?

    func makeUIView(context: Context) -> LiveTrailerHostView {
      let view = LiveTrailerHostView()
      view.backgroundColor = .clear
      view.isUserInteractionEnabled = false
      view.playerLayer.videoGravity = .resizeAspectFill
      view.playerLayer.player = player
      return view
    }

    func updateUIView(_ uiView: LiveTrailerHostView, context: Context) {
      if uiView.playerLayer.player !== player {
        uiView.playerLayer.player = player
      }
    }
  }

  /// In-memory cache for media poster/clip preview preferences so Hero backdrops
  /// and trailer overlays do not hit CFPrefs/UserDefaults on every SwiftUI body
  /// recomputation during active fullscreen playback.
  @MainActor
  public final class MediaAppearancePreferences: ObservableObject {
    public static let livePosterPreviewKey = "appearance.livePosterPreview"
    public static let liveClipPreviewOnWiFiKey = "appearance.liveClipPreviewOnWiFi"
    public static let shared = MediaAppearancePreferences()

    private let defaults: UserDefaults

    @Published public var livePosterPreview: Bool {
      didSet {
        guard livePosterPreview != oldValue else { return }
        defaults.set(livePosterPreview, forKey: Self.livePosterPreviewKey)
      }
    }

    @Published public var liveClipPreviewOnWiFi: Bool {
      didSet {
        guard liveClipPreviewOnWiFi != oldValue else { return }
        defaults.set(liveClipPreviewOnWiFi, forKey: Self.liveClipPreviewOnWiFiKey)
      }
    }

    public init(defaults: UserDefaults = .standard) {
      self.defaults = defaults
      self.livePosterPreview = defaults.object(forKey: Self.livePosterPreviewKey) as? Bool ?? true
      self.liveClipPreviewOnWiFi = defaults.object(forKey: Self.liveClipPreviewOnWiFiKey) as? Bool ?? true
    }

    public func reloadFromDefaults() {
      let nextPoster = defaults.object(forKey: Self.livePosterPreviewKey) as? Bool ?? true
      if livePosterPreview != nextPoster { livePosterPreview = nextPoster }
      let nextClip = defaults.object(forKey: Self.liveClipPreviewOnWiFiKey) as? Bool ?? true
      if liveClipPreviewOnWiFi != nextClip { liveClipPreviewOnWiFi = nextClip }
    }
  }

  /// Seamless muted trailer or 12s Wi-Fi highlight preview displayed inside Hero backdrops
  /// across iPhone, iPad, and Apple TV.
  public struct MediaLiveTrailerOverlay: View {
    let source: MediaLivePreviewSource?
    let paused: Bool
    @Binding var isMuted: Bool
    @Binding var isPlayingLive: Bool
    @ObservedObject private var appearancePreferences = MediaAppearancePreferences.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @StateObject private var controller = LiveTrailerController()

    private var livePosterPreview: Bool { appearancePreferences.livePosterPreview }

    public init(
      source: MediaLivePreviewSource?,
      paused: Bool = false,
      isMuted: Binding<Bool> = .constant(true),
      isPlayingLive: Binding<Bool> = .constant(false)
    ) {
      self.source = source
      self.paused = paused
      _isMuted = isMuted
      _isPlayingLive = isPlayingLive
    }

    public init(
      url: URL?,
      paused: Bool = false,
      isMuted: Binding<Bool> = .constant(true),
      isPlayingLive: Binding<Bool> = .constant(false)
    ) {
      self.init(
        source: url.map { MediaLivePreviewSource(url: $0, kind: .trailer) },
        paused: paused,
        isMuted: isMuted,
        isPlayingLive: isPlayingLive
      )
    }

    private var enabled: Bool {
      livePosterPreview && !reduceMotion && source != nil
    }

    public var body: some View {
      LiveTrailerLayerView(player: controller.player)
        .opacity(controller.isReady && enabled && !paused ? 1 : 0)
        .animation(.easeInOut(duration: 0.7), value: controller.isReady)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear {
          controller.sync(source: source, enabled: enabled, paused: paused, muted: isMuted)
        }
        .onChange(of: source) { _ in
          controller.sync(source: source, enabled: enabled, paused: paused, muted: isMuted)
        }
        .onChange(of: paused) { _ in
          controller.sync(source: source, enabled: enabled, paused: paused, muted: isMuted)
        }
        .onChange(of: isMuted) { _ in
          controller.sync(source: source, enabled: enabled, paused: paused, muted: isMuted)
        }
        .onChange(of: livePosterPreview) { _ in
          controller.sync(source: source, enabled: enabled, paused: paused, muted: isMuted)
        }
        .onChange(of: controller.isReady) { ready in
          isPlayingLive = ready && enabled && !paused
        }
        .onDisappear {
          controller.stop()
          isPlayingLive = false
        }
    }
  }

  /// GPU-composited 2.5D Ken Burns zoom, pan, dual-lobe ambient lighting, and subtle
  /// projector shimmer for hero backdrops across iPhone, iPad, and Apple TV.
  enum MediaDetailScrollSpace {
    static let name = "nastart.mediaDetailScroll"
  }

  private struct MediaDetailScrollParallaxKey: EnvironmentKey {
    static let defaultValue = false
  }

  extension EnvironmentValues {
    public var mediaDetailScrollParallaxEnabled: Bool {
      get { self[MediaDetailScrollParallaxKey.self] }
      set { self[MediaDetailScrollParallaxKey.self] = newValue }
    }
  }

  extension View {
    /// Marks an enclosing `ScrollView` as the coordinate space for `MediaDetailHero`
    /// pull-down stretch and scroll-depth parallax on iOS/iPadOS.
    public func mediaDetailScrollContainer() -> some View {
      #if os(iOS)
        coordinateSpace(name: MediaDetailScrollSpace.name)
          .environment(\.mediaDetailScrollParallaxEnabled, true)
      #else
        self
      #endif
    }

    /// Forces dark status bar / navigation bar chrome and protects the bottom Home Indicator
    /// zone on full-bleed dark cinema detail pages on iOS/iPadOS.
    public func mediaCinemaDetailChrome() -> some View {
      #if os(iOS)
        environment(\.colorScheme, .dark)
          .toolbarBackground(.hidden, for: .navigationBar)
          .toolbarColorScheme(.dark, for: .navigationBar)
          .tint(.white)
          .persistentSystemOverlays(.hidden)
          .safeAreaInset(edge: .bottom, spacing: 0) {
            LinearGradient(
              colors: [
                .clear,
                Color(red: 0.03, green: 0.04, blue: 0.06).opacity(0.68),
                Color(red: 0.03, green: 0.04, blue: 0.06).opacity(0.92)
              ],
              startPoint: .top,
              endPoint: .bottom
            )
            .frame(height: 44)
            .allowsHitTesting(false)
            .ignoresSafeArea(edges: .bottom)
          }
          .background { MediaCinemaDetailAppearanceBridge() }
      #else
        self
      #endif
    }
  }

  #if os(iOS)
    struct MediaCinemaDetailAppearanceBridge: UIViewControllerRepresentable {
      func makeCoordinator() -> Coordinator { Coordinator() }

      func makeUIViewController(context: Context) -> HelperController {
        let vc = HelperController()
        vc.coordinator = context.coordinator
        return vc
      }

      func updateUIViewController(_ uiViewController: HelperController, context: Context) {
        context.coordinator.applyDarkChrome(from: uiViewController)
      }

      private final class TintObserverView: UIView {
        var onAppearanceChange: (() -> Void)?

        override func tintColorDidChange() {
          super.tintColorDidChange()
          onAppearanceChange?()
        }

        override func didMoveToWindow() {
          super.didMoveToWindow()
          if window != nil {
            onAppearanceChange?()
          }
        }
      }

      final class HelperController: UIViewController {
        weak var coordinator: Coordinator?
        private var foregroundObservers: [NSObjectProtocol] = []

        override func loadView() {
          let observerView = TintObserverView()
          observerView.backgroundColor = .clear
          observerView.isUserInteractionEnabled = false
          observerView.onAppearanceChange = { [weak self] in
            guard let self, self.viewIfLoaded?.window != nil else { return }
            self.coordinator?.applyDarkChrome(from: self)
          }
          view = observerView
        }

        override func viewDidLoad() {
          super.viewDidLoad()
          let center = NotificationCenter.default
          let names: [Notification.Name] = [
            UIApplication.willEnterForegroundNotification,
            UIApplication.didBecomeActiveNotification,
          ]
          foregroundObservers = names.map { name in
            center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
              MainActor.assumeIsolated {
                guard let self, self.viewIfLoaded?.window != nil else { return }
                self.coordinator?.applyDarkChrome(from: self)
              }
            }
          }
        }

        deinit {
          let center = NotificationCenter.default
          for observer in foregroundObservers {
            center.removeObserver(observer)
          }
        }

        override func didMove(toParent parent: UIViewController?) {
          super.didMove(toParent: parent)
          coordinator?.applyDarkChrome(from: self)
        }

        override func viewWillAppear(_ animated: Bool) {
          super.viewWillAppear(animated)
          coordinator?.applyDarkChrome(from: self)
        }

        override func viewDidLayoutSubviews() {
          super.viewDidLayoutSubviews()
          if viewIfLoaded?.window != nil {
            coordinator?.applyDarkChrome(from: self)
          }
        }

        override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
          super.traitCollectionDidChange(previousTraitCollection)
          if viewIfLoaded?.window != nil {
            coordinator?.applyDarkChrome(from: self)
          }
        }

        override func viewDidAppear(_ animated: Bool) {
          super.viewDidAppear(animated)
          coordinator?.applyDarkChrome(from: self)
          // Re-apply after UIKit completes fullScreenCover dismissal & orientation restore.
          for delay in [0.0, 0.15, 0.45] {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
              guard let self, self.viewIfLoaded?.window != nil else { return }
              self.coordinator?.applyDarkChrome(from: self)
            }
          }
        }

        override func viewWillDisappear(_ animated: Bool) {
          super.viewWillDisappear(animated)
          guard isMovingFromParent || parent?.isMovingFromParent == true else { return }
          let activeTC = transitionCoordinator ?? parent?.transitionCoordinator ?? navigationController?.transitionCoordinator
          if let activeTC, activeTC.isInteractive {
            // Never mutate navigationItem/tintColor synchronously mid-interactive pop;
            // doing so on iOS 16 NavigationStack can hide the back button or stall the pop.
            activeTC.animate(alongsideTransition: nil) { [weak self] context in
              guard let self else { return }
              if context.isCancelled {
                self.coordinator?.applyDarkChrome(from: self, force: true)
              } else {
                self.coordinator?.restoreOriginalChrome(from: self)
              }
            }
          } else {
            coordinator?.restoreOriginalChrome(from: self)
          }
        }

        override func viewDidDisappear(_ animated: Bool) {
          super.viewDidDisappear(animated)
          if isMovingFromParent || parent?.isMovingFromParent == true {
            coordinator?.restoreOriginalChrome(from: self)
          }
        }
      }

      @MainActor
      final class Coordinator {
        private var savedHostStyle: UIUserInterfaceStyle?
        private var savedNavStyle: UIUserInterfaceStyle?
        private var savedBarStyle: UIUserInterfaceStyle?
        private var savedNavViewTintColor: UIColor?
        private var savedBarTintColor: UIColor?
        private var savedStandardAppearance: UINavigationBarAppearance?
        private var savedScrollEdgeAppearance: UINavigationBarAppearance?
        private var savedCompactAppearance: UINavigationBarAppearance?
        private weak var capturedHostVC: UIViewController?
        private weak var capturedNav: UINavigationController?
        private lazy var darkAppearance: UINavigationBarAppearance = makeDarkTransparentAppearance()
        private var didCapture = false
        private var isApplying = false

        private func enclosingHostAndNav(from vc: UIViewController) -> (UIViewController?, UINavigationController?) {
          var current: UIViewController? = vc
          while let parent = current?.parent, !(parent is UINavigationController) {
            current = parent
          }
          return (current, current?.navigationController ?? vc.navigationController)
        }

        private func makeDarkTransparentAppearance() -> UINavigationBarAppearance {
          let appearance = UINavigationBarAppearance()
          appearance.configureWithTransparentBackground()
          appearance.titleTextAttributes = [.foregroundColor: UIColor.white]
          appearance.largeTitleTextAttributes = [.foregroundColor: UIColor.white]
          let whiteButton = UIBarButtonItemAppearance(style: .plain)
          whiteButton.normal.titleTextAttributes = [.foregroundColor: UIColor.white]
          whiteButton.highlighted.titleTextAttributes = [.foregroundColor: UIColor.white.withAlphaComponent(0.75)]
          appearance.backButtonAppearance = whiteButton
          appearance.buttonAppearance = whiteButton
          appearance.doneButtonAppearance = whiteButton
          return appearance
        }

        func applyDarkChrome(from vc: UIViewController, force: Bool = false) {
          guard !isApplying else { return }
          let (hostVC, nav) = enclosingHostAndNav(from: vc)
          if !force {
            // Skip appearance mutations while a push/pop/interactive transition is in flight.
            if vc.isMovingFromParent || vc.parent?.isMovingFromParent == true || hostVC?.isMovingFromParent == true {
              return
            }
            if vc.transitionCoordinator != nil || hostVC?.transitionCoordinator != nil || nav?.transitionCoordinator != nil {
              return
            }
          }

          isApplying = true
          defer { isApplying = false }

          if !didCapture, hostVC != nil || nav != nil {
            capturedHostVC = hostVC
            capturedNav = nav
            savedHostStyle = hostVC?.overrideUserInterfaceStyle
            savedNavStyle = nav?.overrideUserInterfaceStyle
            savedBarStyle = nav?.navigationBar.overrideUserInterfaceStyle
            savedNavViewTintColor = nav?.view.tintColor
            savedBarTintColor = nav?.navigationBar.tintColor
            savedStandardAppearance = hostVC?.navigationItem.standardAppearance
            savedScrollEdgeAppearance = hostVC?.navigationItem.scrollEdgeAppearance
            savedCompactAppearance = hostVC?.navigationItem.compactAppearance
            didCapture = true
          }

          var didMutate = false
          if let hostVC, hostVC.overrideUserInterfaceStyle != .dark {
            hostVC.overrideUserInterfaceStyle = .dark
            didMutate = true
          }
          if let nav, nav.overrideUserInterfaceStyle != .dark {
            nav.overrideUserInterfaceStyle = .dark
            didMutate = true
          }
          if let bar = nav?.navigationBar, bar.overrideUserInterfaceStyle != .dark {
            bar.overrideUserInterfaceStyle = .dark
            didMutate = true
          }
          if let navView = nav?.view, navView.tintColor != .white {
            navView.tintColor = .white
            didMutate = true
          }
          if let bar = nav?.navigationBar, bar.tintColor != .white {
            bar.tintColor = .white
            didMutate = true
          }
          if let item = hostVC?.navigationItem {
            if item.standardAppearance !== darkAppearance {
              item.standardAppearance = darkAppearance
              didMutate = true
            }
            if item.scrollEdgeAppearance !== darkAppearance {
              item.scrollEdgeAppearance = darkAppearance
              didMutate = true
            }
            if item.compactAppearance !== darkAppearance {
              item.compactAppearance = darkAppearance
              didMutate = true
            }
          }
          if didMutate || force {
            hostVC?.setNeedsStatusBarAppearanceUpdate()
            nav?.setNeedsStatusBarAppearanceUpdate()
            hostVC?.setNeedsUpdateOfHomeIndicatorAutoHidden()
            nav?.setNeedsUpdateOfHomeIndicatorAutoHidden()
          }
        }

        func restoreOriginalChrome(from vc: UIViewController) {
          guard didCapture, !isApplying else { return }
          isApplying = true
          defer { isApplying = false }

          let (currentHostVC, currentNav) = enclosingHostAndNav(from: vc)
          let hostVC = currentHostVC ?? capturedHostVC
          let nav = currentNav ?? capturedNav
          hostVC?.overrideUserInterfaceStyle = savedHostStyle ?? .unspecified
          nav?.overrideUserInterfaceStyle = savedNavStyle ?? .unspecified
          nav?.navigationBar.overrideUserInterfaceStyle = savedBarStyle ?? .unspecified
          nav?.view.tintColor = savedNavViewTintColor
          nav?.navigationBar.tintColor = savedBarTintColor
          hostVC?.navigationItem.standardAppearance = savedStandardAppearance
          hostVC?.navigationItem.scrollEdgeAppearance = savedScrollEdgeAppearance
          hostVC?.navigationItem.compactAppearance = savedCompactAppearance
          hostVC?.setNeedsStatusBarAppearanceUpdate()
          nav?.setNeedsStatusBarAppearanceUpdate()
          hostVC?.setNeedsUpdateOfHomeIndicatorAutoHidden()
          nav?.setNeedsUpdateOfHomeIndicatorAutoHidden()
          didCapture = false
          capturedHostVC = nil
          capturedNav = nil
        }
      }
    }
  #endif

  public struct MediaMotionBackdrop<Content: View>: View {
    let subtle: Bool
    let paused: Bool
    let content: Content
    @ObservedObject private var appearancePreferences = MediaAppearancePreferences.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var drifting = false

    public init(subtle: Bool = false, paused: Bool = false, @ViewBuilder content: () -> Content) {
      self.subtle = subtle
      self.paused = paused
      self.content = content()
    }

    private var motionEnabled: Bool {
      !paused && !reduceMotion && appearancePreferences.livePosterPreview
    }

    public var body: some View {
      GeometryReader { proxy in
        let scale: CGFloat = motionEnabled ? (drifting ? (subtle ? 1.08 : 1.15) : (subtle ? 1.02 : 1.04)) : 1.0
        let shiftX: CGFloat = motionEnabled ? (drifting ? (subtle ? -10 : -18) : (subtle ? 10 : 18)) : 0
        let shiftY: CGFloat = motionEnabled ? (drifting ? (subtle ? -5 : -9) : (subtle ? 5 : 9)) : 0
        content
          .frame(width: proxy.size.width, height: proxy.size.height)
          .scaleEffect(scale, anchor: .center)
          .offset(x: shiftX, y: shiftY)
          .animation(
            motionEnabled
              ? .easeInOut(duration: subtle ? 13 : 14).repeatForever(autoreverses: true)
              : .default,
            value: drifting)
          .frame(width: proxy.size.width, height: proxy.size.height)
          .clipped()
      }
      .task(id: motionEnabled) {
        drifting = false
        guard motionEnabled else { return }
        // Yield briefly past NavigationStack push transition so repeatForever binds cleanly on initial entry.
        try? await Task.sleep(nanoseconds: 60_000_000)
        guard !Task.isCancelled, motionEnabled else { return }
        withAnimation(.easeInOut(duration: subtle ? 13 : 14).repeatForever(autoreverses: true)) {
          drifting = true
        }
      }
      .onDisappear {
        drifting = false
      }
    }
  }

  /// Shared Jellyfin detail presentation. A source supplies artwork, facts and
  /// actions; unavailable metadata stays absent rather than being invented.
  public struct MediaDetailHero<Backdrop: View, Poster: View, Content: View>: View {
    let backdrop: Backdrop
    let poster: Poster
    let content: Content
    let showsPoster: Bool
    let preview: MediaLivePreviewSource?
    let previewPaused: Bool
    @State private var isTrailerMuted = true
    @State private var isPlayingLivePreview = false
    @Environment(\.mediaDetailScrollParallaxEnabled) private var scrollParallaxEnabled
    @Environment(\.horizontalSizeClass) private var widthClass
    @Environment(\.verticalSizeClass) private var heightClass
    @Environment(\.dynamicTypeSize) private var typeSize

    public init(
      showsPoster: Bool = true,
      preview: MediaLivePreviewSource? = nil,
      previewPaused: Bool = false,
      @ViewBuilder backdrop: () -> Backdrop,
      @ViewBuilder poster: () -> Poster,
      @ViewBuilder content: () -> Content
    ) {
      self.showsPoster = showsPoster
      self.preview = preview
      self.previewPaused = previewPaused
      self.backdrop = backdrop()
      self.poster = poster()
      self.content = content()
    }

    public var body: some View {
      #if os(tvOS)
        ZStack(alignment: .leading) {
          MediaMotionBackdrop(paused: previewPaused) {
            backdrop
          }
          MediaLiveTrailerOverlay(
            source: preview,
            paused: previewPaused,
            isMuted: $isTrailerMuted,
            isPlayingLive: $isPlayingLivePreview
          )
          scrim
          HStack(alignment: .center, spacing: 36) {
            if showsPoster {
              artwork
                .frame(width: 200, height: 300)
            }
            content.frame(maxWidth: .infinity, alignment: .leading)
          }
          .padding(.horizontal, 48)
          .padding(.vertical, 44)
          .foregroundStyle(.white)
          .environment(\.colorScheme, .dark)
        }
        .frame(minHeight: 540)
        .overlay(alignment: .topTrailing) {
          if isPlayingLivePreview {
            liveBadgeLabel
              .padding(24)
              .allowsHitTesting(false)
          }
        }
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
          RoundedRectangle(cornerRadius: 20, style: .continuous)
            .stroke(.white.opacity(0.14), lineWidth: 1)
        )
      #else
        Group {
          if typeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 16) {
              if showsPoster { artwork.frame(width: posterWidth, height: posterHeight) }
              content.frame(maxWidth: .infinity, alignment: .leading)
            }
          } else {
            HStack(alignment: .bottom, spacing: 14) {
              if showsPoster {
                artwork
                  .frame(width: posterWidth, height: posterHeight)
              }
              content.frame(maxWidth: .infinity, alignment: .leading)
            }
          }
        }
        // Same 820pt column as the detail body below, so poster and title line up on iPad.
        .frame(maxWidth: 820, alignment: .leading)
        .padding(18)
        .frame(maxWidth: .infinity, minHeight: minimumHeight, alignment: .bottom)
        .background {
          GeometryReader { heroGeo in
            let baseWidth = heroGeo.size.width
            let baseHeight = heroGeo.size.height
            let rawMinY = scrollParallaxEnabled
              ? heroGeo.frame(in: .named(MediaDetailScrollSpace.name)).minY
              : 0
            let pullDown = scrollParallaxEnabled ? min(max(rawMinY, 0), 220) : 0
            let scrollUp = scrollParallaxEnabled ? min(max(-rawMinY, 0), baseHeight) : 0
            let pullScale: CGFloat = 1 + min(pullDown / 300, 0.24)
            let parallaxY: CGFloat = scrollUp * 0.35

            ZStack {
              Group {
                MediaMotionBackdrop {
                  backdrop
                }
                MediaLiveTrailerOverlay(
                  source: preview,
                  paused: previewPaused,
                  isMuted: $isTrailerMuted,
                  isPlayingLive: $isPlayingLivePreview
                )
              }
              .frame(width: baseWidth, height: baseHeight + pullDown)
              .scaleEffect(pullScale, anchor: .center)
              .offset(y: parallaxY)

              scrim
                .frame(width: baseWidth, height: baseHeight + pullDown)
            }
            .frame(width: baseWidth, height: baseHeight + pullDown)
            .clipped()
            .offset(y: -pullDown / 2)
          }
        }
        .overlay(alignment: .topLeading) {
          if isPlayingLivePreview {
            Button {
              isTrailerMuted.toggle()
            } label: {
              HStack(spacing: 6) {
                Image(systemName: isTrailerMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                Text(preview?.kind == .highlightClip ? "实况片花" : "实况预告")
              }
              .font(.caption.weight(.semibold))
              .foregroundStyle(.white)
              .padding(.horizontal, 10)
              .padding(.vertical, 6)
              .background(.black.opacity(0.46), in: Capsule())
              .overlay(Capsule().stroke(.white.opacity(0.22), lineWidth: 0.75))
            }
            .buttonStyle(.plain)
            .padding(.top, 12)
            .padding(.leading, 14)
          }
        }
        .foregroundStyle(.white).environment(\.colorScheme, .dark)
      #endif
    }
    private var liveBadgeLabel: some View {
      HStack(spacing: 8) {
        Circle()
          .fill(Color.orange)
          .frame(width: 8, height: 8)
        Text(preview?.kind == .highlightClip ? "实况片花 · 静音" : "实况预告 · 静音")
          .font(.system(size: 18, weight: .semibold))
          .foregroundStyle(.white.opacity(0.92))
      }
      .padding(.horizontal, 16)
      .padding(.vertical, 8)
      .background(.black.opacity(0.48), in: Capsule())
      .overlay(Capsule().stroke(.white.opacity(0.18), lineWidth: 1))
    }
    private var posterWidth: CGFloat { widthClass == .regular ? 118 : 92 }
    private var posterHeight: CGFloat { posterWidth * 1.5 }
    private var minimumHeight: CGFloat {
      heightClass == .compact ? 220 : (widthClass == .regular ? 390 : 310)
    }
    @ViewBuilder private var scrim: some View {
      #if os(tvOS)
        ZStack {
          LinearGradient(
            colors: [.black.opacity(0.46), .black.opacity(0.68), .black.opacity(0.88)],
            startPoint: .top, endPoint: .bottom)
          LinearGradient(
            colors: [.black.opacity(0.80), .black.opacity(0.56), .black.opacity(0.38)],
            startPoint: .leading, endPoint: .trailing)
        }
      #else
        LinearGradient(
          colors: [.black.opacity(0.14), .black.opacity(0.32), .black.opacity(0.94)],
          startPoint: .top, endPoint: .bottom)
      #endif
    }
    private var artwork: some View {
      Rectangle().fill(.black.opacity(0.24)).overlay {
        GeometryReader { proxy in
          poster.frame(width: proxy.size.width, height: proxy.size.height).clipped()
        }
      }
      .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
      .overlay(
        RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(
          LinearGradient(
            colors: [.white.opacity(0.36), .white.opacity(0.10), .white.opacity(0.20)],
            startPoint: .topLeading, endPoint: .bottomTrailing),
          lineWidth: 0.75)
      )
      .shadow(color: .black.opacity(0.34), radius: 14, y: 6)
    }
  }

  public struct MediaDetailHeading: View {
    let title: String
    let subtitle: String
    let originalTitle: String?
    @Environment(\.dynamicTypeSize) private var typeSize
    public init(title: String, subtitle: String = "", originalTitle: String? = nil) {
      self.title = title
      self.subtitle = subtitle
      self.originalTitle = originalTitle
    }
    public var body: some View {
      VStack(alignment: .leading, spacing: 8) {
        Text(title)
          #if os(tvOS)
            .font(.system(size: 44, weight: .bold)).lineLimit(2)
          #else
            .font(.title.weight(.bold)).lineLimit(typeSize.isAccessibilitySize ? nil : 3)
            .minimumScaleFactor(typeSize.isAccessibilitySize ? 1 : 0.85)
          #endif
          .foregroundStyle(.white).fixedSize(horizontal: false, vertical: true)
        if !subtitle.isEmpty {
          Text(subtitle).font(.subheadline).foregroundStyle(.white.opacity(0.86))
            .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
        }
        if let originalTitle, !originalTitle.isEmpty,
          originalTitle.caseInsensitiveCompare(title) != .orderedSame
        {
          Text(originalTitle).font(.caption).foregroundStyle(.white.opacity(0.7))
            .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
        }
      }
    }
  }

  public struct MediaDetailSection<Content: View>: View {
    let title: Text
    let content: Content
    public init(title: Text, @ViewBuilder content: () -> Content) {
      self.title = title
      self.content = content()
    }
    public var body: some View {
      VStack(alignment: .leading, spacing: 12) {
        title
        #if os(tvOS)
          .font(.system(size: 32, weight: .semibold))
        #else
          .font(.title3.weight(.bold))
        #endif
        .accessibilityAddTraits(.isHeader)
        content
      }.frame(maxWidth: .infinity, alignment: .leading)
    }
  }

  /// Providers supply the available content; the order and spacing belong to
  /// the detail page rather than to a particular library's entry point.
  public struct MediaDetailInformation<Credits: View, Related: View, Supplement: View>: View {
    let studios: [String]
    let credits: Credits
    let related: Related
    let supplement: Supplement
    public init(studios: [String], @ViewBuilder credits: () -> Credits,
                @ViewBuilder related: () -> Related, @ViewBuilder supplement: () -> Supplement) {
      self.studios = studios
      self.credits = credits()
      self.related = related()
      self.supplement = supplement()
    }
    public var body: some View {
      VStack(alignment: .leading, spacing: spacing) {
        credits
        if !studios.isEmpty {
          Text(networkL("制作：") + studios.joined(separator: " · "))
            #if os(tvOS)
              .font(.system(size: 24))
            #else
              .font(.caption)
            #endif
            .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            .accessibilityIdentifier("media.detail.production")
        }
        related
        supplement
      }.frame(maxWidth: .infinity, alignment: .leading)
    }
    private var spacing: CGFloat {
      #if os(tvOS)
        38
      #else
        22
      #endif
    }
  }

  /// Secondary technical/source information uses the same disclosure in
  /// server and folder libraries, leaving the film in the foreground.
  public struct MediaDetailDisclosure<Content: View>: View {
    let title: Text
    let identifier: String
    let content: Content
    @State private var expanded: Bool
    let focus: FocusState<String?>.Binding?
    let focusID: String?
    public init(title: Text, identifier: String, initiallyExpanded: Bool = false,
                focus: FocusState<String?>.Binding? = nil, focusID: String? = nil,
                @ViewBuilder content: () -> Content) {
      self.title = title; self.identifier = identifier; self.content = content()
      self.focus = focus; self.focusID = focusID; _expanded = State(initialValue: initiallyExpanded)
    }
    public var body: some View {
      VStack(alignment: .leading, spacing: 12) {
        toggle
        if expanded { content }
      }.frame(maxWidth: .infinity, alignment: .leading)
    }
    @ViewBuilder private var toggle: some View {
      let button = Button { expanded.toggle() } label: {
          HStack {
            title
            Spacer(minLength: 16)
            Image(systemName: expanded ? "chevron.up" : "chevron.down")
          }.contentShape(Rectangle())
        }
        .buttonStyle(MediaDetailDisclosureStyle())
        .accessibilityIdentifier(identifier)
        .accessibilityValue(expanded ? "已展开" : "已折叠")
      if let focus, let focusID { button.focused(focus, equals: focusID) }
      else { button }
    }
  }
  private struct MediaDetailDisclosureStyle: ButtonStyle {
    @Environment(\.isFocused) private var focused
    func makeBody(configuration: Configuration) -> some View {
      configuration.label
        #if os(tvOS)
        .font(.system(size: 28, weight: .medium)).frame(minHeight: 54)
        #else
        .font(.subheadline.weight(.semibold)).frame(minHeight: 40)
        #endif
        .foregroundStyle(.secondary).padding(.horizontal, 14)
        .background(Color.primary.opacity(focused ? 0.10 : 0.035), in: RoundedRectangle(cornerRadius: 12))
        .opacity(configuration.isPressed ? 0.7 : 1)
    }
  }

  /// One field surface and reading order for server and folder details.
  public struct MediaDetailMetadataRows<Content: View>: View {
    let content: Content
    public init(@ViewBuilder content: () -> Content) { self.content = content() }
    public var body: some View {
      VStack(alignment: .leading, spacing: 0) { content }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.primary.opacity(0.035), in: RoundedRectangle(cornerRadius: 12))
    }
  }
  public struct MediaDetailMetadataRow: View {
    let title: Text
    let value: String
    @Environment(\.dynamicTypeSize) private var typeSize
    public init(title: Text, value: String) { self.title = title; self.value = value }
    public var body: some View {
      if let value = MediaDetailSummary.normalized(value) {
        Group {
          if typeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 5) {
              title.foregroundStyle(.secondary)
              Text(value).font(valueFont).foregroundStyle(.primary)
            }
          } else {
            HStack(alignment: .top, spacing: 16) {
              title.foregroundStyle(.secondary).frame(width: labelWidth, alignment: .leading)
              Text(value).font(valueFont).foregroundStyle(.primary)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
          }
        }.font(labelFont).fixedSize(horizontal: false, vertical: true)
          .frame(maxWidth: .infinity, alignment: .leading)
          .padding(.horizontal, 14).padding(.vertical, 12)
          .accessibilityElement(children: .combine)
      }
    }
    private var labelWidth: CGFloat {
      #if os(tvOS)
      160
      #else
      88
      #endif
    }
    private var labelFont: Font {
      #if os(tvOS)
      .system(size: 24)
      #else
      .subheadline
      #endif
    }
    private var valueFont: Font {
      #if os(tvOS)
      .system(size: 28, weight: .medium)
      #else
      .subheadline.weight(.medium)
      #endif
    }
  }
  /// Only supplied file properties are rendered. No media probe or playback
  /// negotiation is performed to fill a missing value.
  public struct MediaDetailFileProperties: View {
    let name: String?
    let container: String?
    let size: String?
    let bitrate: String?
    let nameLabel: Text
    let containerLabel: Text
    let sizeLabel: Text
    let bitrateLabel: Text
    public init(path: String? = nil, container: String? = nil, size: Int64? = nil, bitrate: Int64? = nil,
                nameLabel: Text = Text("文件"), containerLabel: Text = Text("封装"),
                sizeLabel: Text = Text("大小"), bitrateLabel: Text = Text("码率")) {
      self.name = MediaDetailSummary.normalized(path).flatMap { MediaDetailSummary.normalized(URL(fileURLWithPath: $0).lastPathComponent) }
      self.container = MediaDetailSummary.normalized(container)?.uppercased()
      self.size = size.flatMap { $0 > 0 ? ByteCountFormatter.string(fromByteCount: $0, countStyle: .file) : nil }
      self.bitrate = bitrate.flatMap { $0 > 0 ? String(format: "%.1f Mbps", Double($0) / 1_000_000) : nil }
      self.nameLabel = nameLabel; self.containerLabel = containerLabel; self.sizeLabel = sizeLabel; self.bitrateLabel = bitrateLabel
    }
    public var hasValues: Bool { name != nil || container != nil || size != nil || bitrate != nil }
    public var body: some View {
      Group {
        if let name { MediaDetailMetadataRow(title: nameLabel, value: name) }
        if let container { MediaDetailMetadataRow(title: containerLabel, value: container) }
        if let size { MediaDetailMetadataRow(title: sizeLabel, value: size) }
        if let bitrate { MediaDetailMetadataRow(title: bitrateLabel, value: bitrate) }
      }
    }
  }

  /// A visible file chooser for a presentation group, separate from technical
  /// disclosure. It never chooses a main feature or starts the next segment.
  public struct MediaDetailFileSelection<Content: View>: View {
    public enum Kind { case segments, disc }
    let kind: Kind
    let count: Int
    let content: Content
    public init(kind: Kind, count: Int, @ViewBuilder content: () -> Content) {
      self.kind = kind; self.count = count; self.content = content()
    }
    public var body: some View {
      MediaDetailSection(title: Text(kind == .segments ? "选择分段" : "选择原盘文件")) {
        Text(kind == .segments
          ? "共 \(count) 个文件，按顺序选择播放；暂不自动连播。"
          : "共 \(count) 个内部文件，尚未识别主影片，请按文件选择。")
          #if os(tvOS)
          .font(.system(size: 24))
          #else
          .font(.caption)
          #endif
          .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        VStack(alignment: .leading, spacing: 8) { content }
      }
    }
  }

  /// Explains an existing source limitation without presenting a disabled play
  /// action or changing which files the source can play.
  public struct MediaDetailPlaybackNotice: View {
    public enum Reason {
      case discImage, sourceUnavailable, unsupportedFile
      var title: String {
        switch self {
        case .discImage: return networkL("ISO 原盘镜像")
        case .sourceUnavailable: return networkL("此来源暂不能播放")
        case .unsupportedFile: return networkL("此文件暂不能播放")
        }
      }
      var message: String {
        switch self {
        case .discImage: return networkL("当前入口暂不支持直接播放 ISO，影片资料仍可浏览。")
        case .sourceUnavailable: return networkL("当前连接可浏览影片资料，暂未提供播放入口。")
        case .unsupportedFile: return networkL("可以继续查看影片资料与文件信息。")
        }
      }
      var inlineMessage: String {
        switch self {
        case .discImage: return networkL("当前入口暂不支持播放 ISO")
        case .sourceUnavailable: return networkL("此来源暂不提供播放")
        case .unsupportedFile: return networkL("当前入口暂不支持播放")
        }
      }
    }
    let reason: Reason
    let accent: Color
    public init(reason: Reason, accent: Color = .accentColor) { self.reason = reason; self.accent = accent }
    public var body: some View {
      HStack(alignment: .top, spacing: 12) {
        Image(systemName: "info.circle").foregroundStyle(accent).accessibilityHidden(true)
        VStack(alignment: .leading, spacing: 6) {
          Text(reason.title).font(titleFont).foregroundStyle(.primary)
          Text(reason.message).foregroundStyle(.secondary)
        }.fixedSize(horizontal: false, vertical: true)
      }.font(messageFont).frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("media.detail.playback.notice")
    }
    private var titleFont: Font {
      #if os(tvOS)
      .system(size: 28, weight: .medium)
      #else
      .subheadline.weight(.medium)
      #endif
    }
    private var messageFont: Font {
      #if os(tvOS)
      .system(size: 24)
      #else
      .subheadline
      #endif
    }
  }

  /// Providers supply the original name, known format/size, and an optional
  /// existing selection action. A missing action stays readable, not tappable.
  public struct MediaDetailFileRow: View {
    let name: String
    let subtitle: String
    let accent: Color
    let select: (() -> Void)?
    let unavailability: MediaDetailPlaybackNotice.Reason
    let focus: FocusState<String?>.Binding?
    let focusID: String?
    @Environment(\.dynamicTypeSize) private var typeSize
    public init(name: String, subtitle: String, accent: Color = .accentColor, select: (() -> Void)? = nil,
                unavailability: MediaDetailPlaybackNotice.Reason = .unsupportedFile,
                focus: FocusState<String?>.Binding? = nil, focusID: String? = nil) {
      self.focus = focus; self.focusID = focusID
      self.name = name; self.subtitle = subtitle; self.accent = accent; self.select = select; self.unavailability = unavailability
    }
    public var body: some View {
      Group {
        if let select {
          selectable(select)
        } else {
          label.padding(14)
            .background(Color.primary.opacity(0.035), in: RoundedRectangle(cornerRadius: 12))
        }
      }
    }
    @ViewBuilder private func selectable(_ action: @escaping () -> Void) -> some View {
      let button = Button(action: action) { label }.buttonStyle(MediaDetailFileChoiceStyle(accent: accent))
      #if os(tvOS)
      if let focus, let focusID { button.focused(focus, equals: focusID) }
      else { button }
      #else
      button
      #endif
    }
    private var label: some View {
      HStack(alignment: .top, spacing: 12) {
        Image(systemName: select == nil ? "doc" : "play.circle")
          .foregroundStyle(accent).accessibilityHidden(true)
        VStack(alignment: .leading, spacing: 5) {
          Text(name).font(nameFont).foregroundStyle(.primary)
            .lineLimit(typeSize.isAccessibilitySize ? nil : 2).truncationMode(.middle)
          if !subtitle.isEmpty { Text(subtitle).foregroundStyle(.secondary) }
          if select == nil { Text(unavailability.inlineMessage).foregroundStyle(.secondary) }
        }.fixedSize(horizontal: false, vertical: true)
        Spacer(minLength: 0)
      }.font(detailFont).frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle()).accessibilityElement(children: .combine)
    }
    private var nameFont: Font {
      #if os(tvOS)
      .system(size: 28, weight: .medium)
      #else
      .subheadline.weight(.medium)
      #endif
    }
    private var detailFont: Font {
      #if os(tvOS)
      .system(size: 24)
      #else
      .caption
      #endif
    }
  }
  private struct MediaDetailFileChoiceStyle: ButtonStyle {
    let accent: Color
    func makeBody(configuration: Configuration) -> some View {
      configuration.label.modifier(MediaDetailFileChoiceFrame(accent: accent, pressed: configuration.isPressed))
    }
  }
  private struct MediaDetailFileChoiceFrame: ViewModifier {
    let accent: Color
    let pressed: Bool
    @Environment(\.isFocused) private var focused
    func body(content: Content) -> some View {
      content.padding(14)
        .background(focused ? accent.opacity(0.14) : Color.primary.opacity(0.035), in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(focused ? accent : .clear, lineWidth: 2))
        .opacity(pressed ? 0.7 : 1)
    }
  }

  /// One touch-row presentation for server and folder episodes. Providers keep
  /// their artwork URLs and resume values; this view owns only layout.
  public struct MediaEpisodeRow<Artwork: View>: View {
    let title: String
    let subtitle: String
    let progress: Double?
    let accent: Color
    let artwork: Artwork
    @Environment(\.dynamicTypeSize) private var typeSize
    public init(title: String, subtitle: String = "", progress: Double? = nil,
                accent: Color = .accentColor, @ViewBuilder artwork: () -> Artwork) {
      self.title = title; self.subtitle = subtitle; self.progress = progress
      self.accent = accent; self.artwork = artwork()
    }
    public var body: some View {
      HStack(alignment: .top, spacing: 14) {
        artwork.frame(width: artworkWidth, height: artworkWidth * 9 / 16).clipped()
          .overlay(alignment: .bottomLeading) {
            if let progress, progress.isFinite, progress > 0 {
              Rectangle().fill(accent).frame(width: artworkWidth * min(1, progress), height: 3)
            }
          }
          .clipShape(RoundedRectangle(cornerRadius: 8)).accessibilityHidden(true)
          #if DEBUG && os(tvOS)
          .stackedEpisodeLayoutProbe("artwork")
          #endif
        VStack(alignment: .leading, spacing: titleSpacing) {
          Text(title).font(titleFont).foregroundStyle(.primary)
            #if os(tvOS)
            .lineSpacing(3)
            #endif
            .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
            .fixedSize(horizontal: false, vertical: true)
            #if DEBUG && os(tvOS)
            .stackedEpisodeLayoutProbe("title")
            #endif
          if !subtitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            Text(subtitle).font(subtitleFont).foregroundStyle(.secondary)
              .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
              .fixedSize(horizontal: false, vertical: true)
          }
        }
        #if os(tvOS)
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity, minHeight: artworkWidth * 9 / 16, alignment: .topLeading)
        #else
        .frame(maxWidth: .infinity, alignment: .leading)
        #endif
        Image(systemName: "chevron.right").font(.caption.weight(.semibold))
          .foregroundStyle(.secondary).accessibilityHidden(true)
          #if os(tvOS)
          .frame(maxHeight: .infinity, alignment: .center)
          #endif
      }.contentShape(Rectangle()).accessibilityElement(children: .combine)
    }
    private var titleSpacing: CGFloat {
      #if os(tvOS)
      6
      #else
      5
      #endif
    }
    private var artworkWidth: CGFloat {
      #if os(tvOS)
      224
      #else
      typeSize.isAccessibilitySize ? 96 : 132
      #endif
    }
    private var titleFont: Font {
      #if os(tvOS)
      .system(size: 28, weight: .semibold)
      #else
      .body.weight(.semibold)
      #endif
    }
    private var subtitleFont: Font {
      #if os(tvOS)
      .system(size: 24)
      #else
      .caption
      #endif
    }
  }

  public struct MediaDetailSummary: View {
    let text: String
    let lines: Int?
    @Environment(\.dynamicTypeSize) private var typeSize
    public init(_ text: String, lines: Int? = nil) {
      self.text = text
      self.lines = lines
    }
    /// Preserve paragraphs inside real copy, but never manufacture an empty synopsis.
    public static func normalized(_ value: String?) -> String? {
      guard let value = value?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty else { return nil }
      return value
    }
    public var body: some View {
      Group {
        if let text = Self.normalized(text) {
          Text(text)
            #if os(tvOS)
              .font(.system(size: 26, weight: .regular))
              .foregroundStyle(Color(white: 0.92))
              .lineSpacing(6)
              .frame(maxWidth: .infinity, alignment: .leading)
              .lineLimit(lines)
            #else
              .font(.body).foregroundStyle(.primary).lineSpacing(5)
              .lineLimit(typeSize.isAccessibilitySize ? nil : lines)
            #endif
            .fixedSize(horizontal: false, vertical: true)
        }
      }
    }
  }

  public struct MediaDetailFact: View {
    let value: String
    let symbol: String
    let accent: Color
    public init(value: String, symbol: String, accent: Color = .secondary) {
      self.value = value
      self.symbol = symbol
      self.accent = accent
    }
    @ViewBuilder private var content: some View {
      #if os(tvOS)
        // tvOS Label keeps a wide icon column; facts read as one compact chip.
        HStack(spacing: 8) {
          Image(systemName: symbol).foregroundStyle(accent)
          Text(value).lineLimit(2).fixedSize(horizontal: false, vertical: true)
        }.accessibilityElement(children: .combine)
      #else
        Label {
          Text(value).lineLimit(2).fixedSize(horizontal: false, vertical: true)
        } icon: {
          Image(systemName: symbol).foregroundStyle(accent)
        }
      #endif
    }
    public var body: some View {
      content
      #if os(tvOS)
        .font(.system(size: 26, weight: .medium))
      #else
        .mediaTextRole(.helperStatus, weight: .medium)
      #endif
      .padding(.horizontal, 10).padding(.vertical, 7)
      .background(
        Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
    }
  }

  public struct MediaDetailFactsModel: Sendable {
    public var rating: Double?
    public var officialRating: String?
    public var duration: String?
    public var video: String?
    public var audio: String?
    public var date: String?
    public var genres: [String]
    public init(rating: Double? = nil, officialRating: String? = nil, duration: String? = nil,
                video: String? = nil, audio: String? = nil, date: String? = nil, genres: [String] = []) {
      self.rating = rating; self.officialRating = officialRating; self.duration = duration
      self.video = video; self.audio = audio; self.date = date; self.genres = genres
    }
  }
  public struct MediaDetailFacts: View {
    let model: MediaDetailFactsModel
    public init(_ model: MediaDetailFactsModel) { self.model = model }
    public var body: some View {
      if hasFacts {
        VStack(alignment: .leading, spacing: 12) {
          MediaDetailFactFlow(spacing: 12) {
            if let value = model.rating, value.isFinite { MediaDetailFact(value: String(format: "%.1f", value), symbol: "star.fill", accent: .yellow) }
            if let value = nonempty(model.officialRating) { MediaDetailFact(value: value, symbol: "person.crop.rectangle") }
            if let value = nonempty(model.duration) { MediaDetailFact(value: value, symbol: "clock") }
            if let value = nonempty(model.video) { MediaDetailFact(value: value, symbol: "film") }
            if let value = nonempty(model.audio) { MediaDetailFact(value: value, symbol: "speaker.wave.2") }
            if let value = nonempty(model.date) { MediaDetailFact(value: value, symbol: "calendar") }
          }
          if !model.genres.isEmpty {
            Label(model.genres.joined(separator: " · "), systemImage: "tag")
              #if os(tvOS)
                .font(.system(size: 24))
              #else
                .mediaTextRole(.helperStatus, weight: .medium)
              #endif
              .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
          }
        }
      }
    }
    private func nonempty(_ value: String?) -> String? { value.flatMap { $0.isEmpty ? nil : $0 } }
    private var hasFacts: Bool {
      model.rating != nil || !model.genres.isEmpty || [model.officialRating, model.duration, model.video, model.audio, model.date].contains { nonempty($0) != nil }
    }
  }

  public struct MediaDetailActionRow<Content: View>: View {
    let content: Content
    public init(@ViewBuilder content: () -> Content) { self.content = content() }
    public var body: some View {
      HStack(spacing: spacing) { content }
    }
    private var spacing: CGFloat {
      #if os(tvOS)
      28
      #else
      10
      #endif
    }
  }

  public struct MediaDetailActionStyle: ButtonStyle {
    let accent: Color
    public init(accent: Color) { self.accent = accent }
    public func makeBody(configuration: Configuration) -> some View {
      configuration.label.modifier(
        MediaDetailActionFrame(accent: accent, pressed: configuration.isPressed))
    }
  }
  private struct MediaDetailActionFrame: ViewModifier {
    let accent: Color
    let pressed: Bool
    @Environment(\.isEnabled) private var enabled
    @Environment(\.isFocused) private var focused
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func body(content: Content) -> some View {
      #if os(tvOS)
        content.labelStyle(.titleAndIcon).font(.system(size: 26, weight: .semibold))
          .frame(minWidth: 210, minHeight: 56).padding(.horizontal, 24)
          .foregroundStyle(enabled ? Color(red: 0.08, green: 0.08, blue: 0.10) : Color.secondary)
          .background(enabled ? (focused ? accent : Color(red: 0.96, green: 0.96, blue: 0.95)) : disabledFill)
          .clipShape(Capsule())
          .overlay(Capsule().stroke(focused ? .white : .clear, lineWidth: 3))
          .scaleEffect(focused && !reduceMotion ? 1.05 : 1)
          .shadow(color: .black.opacity(focused ? 0.35 : 0.15), radius: 14, y: 8)
          .opacity(pressed ? 0.8 : 1)
          .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: focused)
      #else
        content.labelStyle(.titleAndIcon).font(.headline.weight(.semibold))
          .frame(maxWidth: .infinity, minHeight: 48)
          .foregroundStyle(enabled ? (focused ? Color.black : Color.white) : Color.secondary)
          .background(enabled ? accent : disabledFill)
          .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
          .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(focused ? .white : .clear, lineWidth: 3))
          .opacity(pressed ? 0.8 : 1)
      #endif
    }
    /// 禁用态用灰底和次要文字色，与 App 的主按钮一致；不再用降低透明度的强调色。
    private var disabledFill: Color {
      #if os(tvOS)
        Color.gray.opacity(0.3)
      #else
        Color(.systemGray4)
      #endif
    }
  }

  /// The host keeps its own item identities and eager/lazy row, while all
  /// providers share clipping and space for remote focus outlines.
  public struct MediaDetailPeopleScroller<Content: View>: View {
    let content: Content
    public init(@ViewBuilder content: () -> Content) { self.content = content() }
    public var body: some View {
      #if os(tvOS)
        unclipped.focusSection()
      #else
        scroll
      #endif
    }
    private var scroll: some View {
      ScrollView(.horizontal, showsIndicators: false) {
        content
          #if os(tvOS)
          .padding(12)
          #endif
      }
    }
    #if os(tvOS)
      @ViewBuilder private var unclipped: some View {
        if #available(tvOS 17.0, *) { scroll.scrollClipDisabled() }
        else { scroll }
      }
    #endif
  }

  /// A read-only focus target, with no empty biography action or new screen.
  public struct MediaFocusablePerson<Content: View>: View {
    let accent: Color
    let content: Content
    let detailFocus: FocusState<String?>.Binding?
    let focusID: String?
    #if os(tvOS)
      @FocusState private var focused: Bool
    #endif
    public init(accent: Color, focus: FocusState<String?>.Binding? = nil, focusID: String? = nil,
                @ViewBuilder content: () -> Content) {
      self.accent = accent; self.detailFocus = focus; self.focusID = focusID; self.content = content()
    }
    public var body: some View {
      #if os(tvOS)
        if let detailFocus, let focusID {
          MediaPersonFocusFrame(focused: detailFocus.wrappedValue == focusID, accent: accent) { content }
            .focusable().focused(detailFocus, equals: focusID)
        } else {
          MediaPersonFocusFrame(focused: focused, accent: accent) { content }
            .focusable().focused($focused)
        }
      #else
        content
      #endif
    }
  }

  /// Explicit focus lets existing detail navigation keep its FocusState IDs.
  public struct MediaPersonFocusFrame<Content: View>: View {
    let focused: Bool
    let accent: Color
    let content: Content
    public init(focused: Bool, accent: Color, @ViewBuilder content: () -> Content) {
      self.focused = focused; self.accent = accent; self.content = content()
    }
    public var body: some View {
      content.padding(10)
        .background(focused ? accent.opacity(0.16) : .clear, in: RoundedRectangle(cornerRadius: 19))
        .overlay(RoundedRectangle(cornerRadius: 19).stroke(focused ? accent : .clear, lineWidth: 3))
    }
  }

  /// No empty portrait boxes, and no absence claim while reads are pending.
  public struct MediaDetailCreditsNotice: View {
    let availability: MediaCreditsAvailability
    let loading: Text
    let missing: Text
    let unavailable: Text
    public init(availability: MediaCreditsAvailability,
                loading: Text = Text("正在读取演职资料…"),
                missing: Text = Text("现有资料未提供演职人员信息。"),
                unavailable: Text = Text("演职资料暂未读取，现有信息已保留。")) {
      self.availability = availability
      self.loading = loading; self.missing = missing; self.unavailable = unavailable
    }
    public var body: some View {
      HStack(alignment: .top, spacing: 8) {
        if availability == .loading { ProgressView().controlSize(.small).accessibilityHidden(true) }
        message.fixedSize(horizontal: false, vertical: true)
      }
      #if os(tvOS)
      .font(.system(size: 24))
      #else
      .font(.caption)
      #endif
      .foregroundStyle(.secondary)
      .accessibilityElement(children: .combine)
      .accessibilityIdentifier("media.detail.credits.notice")
    }
    private var message: Text {
      switch availability {
      case .loading: return loading
      case .missing: return missing
      case .unavailable: return unavailable
      }
    }
  }

  /// Neutral artwork for a person; it does not infer a loading/failure state.
  public struct MediaPersonPlaceholder: View {
    public init() {}
    public var body: some View {
      ZStack {
        Color.primary.opacity(0.06)
        Image(systemName: "person.fill").font(.largeTitle).foregroundStyle(.secondary)
      }.accessibilityHidden(true)
    }
  }

  public struct MediaDetailPersonCard<Artwork: View>: View {
    let name: String
    let role: String
    let artwork: Artwork
    @Environment(\.dynamicTypeSize) private var typeSize
    public init(name: String, role: String, @ViewBuilder artwork: () -> Artwork) {
      self.name = name
      self.role = role
      self.artwork = artwork()
    }
    public var body: some View {
      #if os(tvOS)
        VStack(alignment: .leading, spacing: 10) {
          artwork.frame(width: 160, height: 160).clipped().clipShape(Circle())
          Text(name).font(.system(size: 28, weight: .semibold)).lineLimit(2, reservesSpace: true)
          if !role.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            Text(networkRoleText(role)).font(.system(size: 24)).foregroundStyle(.secondary).lineLimit(2)
          }
        }.frame(width: 160, alignment: .leading).accessibilityElement(children: .combine)
      #else
        VStack(alignment: .leading, spacing: 7) {
          artwork.frame(width: cardWidth, height: typeSize.isAccessibilitySize ? 200 : 132).clipShape(
            RoundedRectangle(cornerRadius: 7, style: .continuous))
          Text(name).font(.caption.weight(.semibold)).foregroundStyle(.primary)
            .lineLimit(typeSize.isAccessibilitySize ? nil : 2).fixedSize(horizontal: false, vertical: true)
          if !role.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            Text(networkRoleText(role)).font(.caption2).foregroundStyle(typeSize.isAccessibilitySize ? Color.primary : .secondary)
              .lineLimit(typeSize.isAccessibilitySize ? nil : 2).fixedSize(horizontal: false, vertical: true)
          }
        }.frame(width: cardWidth, alignment: .leading).accessibilityElement(children: .combine)
      #endif
    }
    private var cardWidth: CGFloat { typeSize.isAccessibilitySize ? 160 : 104 }
  }
public struct MediaDetailFactFlow: Layout {
    public var spacing: CGFloat
    var centered = false
    public init(spacing: CGFloat = 12) { self.spacing = spacing }
    init(spacing: CGFloat, centered: Bool) { self.spacing = spacing; self.centered = centered }
    private func positions(width: CGFloat, subviews: Subviews) -> [(CGPoint, CGSize)] {
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0
        let items = subviews.map { view in
            let ideal = view.sizeThatFits(.unspecified)
            let itemWidth = min(width, ceil(ideal.width))
            let size = view.sizeThatFits(ProposedViewSize(width: itemWidth, height: nil))
            if x > 0 && x + itemWidth > width {
                x = 0; y += rowHeight + spacing; rowHeight = 0
            }
            let point = CGPoint(x: x, y: y)
            x += itemWidth + spacing; rowHeight = max(rowHeight, size.height)
            return (point, CGSize(width: itemWidth, height: size.height))
        }
        guard centered else { return items }
        var rowWidths: [CGFloat: CGFloat] = [:]
        for (point, size) in items { rowWidths[point.y] = point.x + size.width }
        return items.map { point, size in
            (CGPoint(x: point.x + (width - (rowWidths[point.y] ?? width)) / 2, y: point.y), size)
        }
    }
    public func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let natural = subviews.reduce(CGFloat(0)) { $0 + $1.sizeThatFits(.unspecified).width + spacing }
        let width = max(1, proposal.width ?? natural)
        let rows = positions(width: width, subviews: subviews)
        return CGSize(width: width, height: rows.map { $0.0.y + $0.1.height }.max() ?? 0)
    }
    public func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (view, placement) in zip(subviews, positions(width: max(1, bounds.width), subviews: subviews)) {
            view.place(at: CGPoint(x: bounds.minX + placement.0.x, y: bounds.minY + placement.0.y),
                anchor: .topLeading, proposal: ProposedViewSize(placement.1))
        }
    }
}

  /// Full-bleed cinema Hero shared by iOS/iPadOS (editorial portrait poster feathering into
  /// ambient color wash) and tvOS (100% edge-to-edge viewport stage without outer frame borders).
  public struct MediaCinemaDetailHero<Backdrop: View, Logo: View, Content: View>: View {
    let ambientColor: Color
    let preview: MediaLivePreviewSource?
    let previewPaused: Bool
    let backdrop: Backdrop
    let logo: Logo
    let content: Content

    @State private var isTrailerMuted = true
    @State private var isPlayingLivePreview = false
    @Environment(\.mediaDetailScrollParallaxEnabled) private var scrollParallaxEnabled
    @Environment(\.horizontalSizeClass) private var widthClass
    @Environment(\.verticalSizeClass) private var heightClass
    @Environment(\.dynamicTypeSize) private var typeSize

    public init(
      ambientColor: Color = MediaAmbientPalette.fallback.primaryColor,
      preview: MediaLivePreviewSource? = nil,
      previewPaused: Bool = false,
      @ViewBuilder backdrop: () -> Backdrop,
      @ViewBuilder logo: () -> Logo,
      @ViewBuilder content: () -> Content
    ) {
      self.ambientColor = ambientColor
      self.preview = preview
      self.previewPaused = previewPaused
      self.backdrop = backdrop()
      self.logo = logo()
      self.content = content()
    }

    public var body: some View {
      #if os(tvOS)
        ZStack(alignment: .bottomLeading) {
          ZStack {
            MediaMotionBackdrop(paused: previewPaused) {
              backdrop
            }
            MediaLiveTrailerOverlay(
              source: preview,
              paused: previewPaused,
              isMuted: $isTrailerMuted,
              isPlayingLive: $isPlayingLivePreview
            )
            // Dual-axis cinema scrim: readable left-column copy + bottom fade into shelves.
            LinearGradient(
              colors: [.black.opacity(0.84), .black.opacity(0.46), .black.opacity(0.10)],
              startPoint: .leading,
              endPoint: .trailing
            )
            LinearGradient(
              stops: [
                .init(color: .black.opacity(0.18), location: 0.0),
                .init(color: .clear, location: 0.28),
                .init(color: .black.opacity(0.55), location: 0.72),
                .init(color: ambientColor, location: 1.0)
              ],
              startPoint: .top,
              endPoint: .bottom
            )
          }
          .ignoresSafeArea(.container, edges: .top)

          VStack(alignment: .leading, spacing: 18) {
            logo
            content
          }
          .frame(maxWidth: 980, alignment: .leading)
          .padding(.leading, 84)
          .padding(.trailing, 48)
          .padding(.top, 56)
          .padding(.bottom, 40)
          .foregroundStyle(.white)
          .environment(\.colorScheme, .dark)
        }
        .frame(maxWidth: .infinity, minHeight: 660, alignment: .bottomLeading)
        .overlay(alignment: .topTrailing) {
          if isPlayingLivePreview {
            HStack(spacing: 8) {
              Circle().fill(Color.orange).frame(width: 8, height: 8)
              Text(preview?.kind == .highlightClip ? "实况片花 · 静音" : "实况预告 · 静音")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(.white.opacity(0.92))
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(.black.opacity(0.48), in: Capsule())
            .overlay(Capsule().stroke(.white.opacity(0.18), lineWidth: 1))
            .padding(.top, 36)
            .padding(.trailing, 48)
            .allowsHitTesting(false)
          }
        }
      #else
        VStack(spacing: 12) {
          logo
          content
        }
        .frame(maxWidth: 740)
        .padding(.horizontal, 20)
        .padding(.top, 96)
        .padding(.bottom, 16)
        .frame(maxWidth: .infinity, minHeight: heroHeight, alignment: .bottom)
        .background {
          GeometryReader { heroGeo in
            let baseWidth = heroGeo.size.width
            let baseHeight = heroGeo.size.height
            let rawMinY = scrollParallaxEnabled
              ? heroGeo.frame(in: .named(MediaDetailScrollSpace.name)).minY
              : 0
            let pullDown = scrollParallaxEnabled ? min(max(rawMinY, 0), 240) : 0
            let scrollUp = scrollParallaxEnabled ? min(max(-rawMinY, 0), baseHeight) : 0
            let pullScale: CGFloat = 1 + min(pullDown / 280, 0.24)
            let parallaxY: CGFloat = scrollUp * 0.35

            ZStack {
              Group {
                MediaMotionBackdrop(paused: previewPaused) {
                  backdrop
                }
                MediaLiveTrailerOverlay(
                  source: preview,
                  paused: previewPaused,
                  isMuted: $isTrailerMuted,
                  isPlayingLive: $isPlayingLivePreview
                )
              }
              .frame(width: baseWidth, height: baseHeight + pullDown)
              .scaleEffect(pullScale, anchor: .center)
              .offset(y: parallaxY)

              // Top status/nav legibility shield: keeps white Back/nav glyphs >= 4.5:1 even on pure white posters.
              LinearGradient(
                stops: [
                  .init(color: .black.opacity(0.66), location: 0.0),
                  .init(color: .black.opacity(0.56), location: 0.18),
                  .init(color: .clear, location: 0.34)
                ],
                startPoint: .top,
                endPoint: .bottom
              )
              LinearGradient(
                stops: [
                  .init(color: .clear, location: 0.36),
                  .init(color: .black.opacity(0.58), location: 0.62),
                  .init(color: ambientColor.opacity(0.94), location: 0.88),
                  .init(color: ambientColor, location: 1.0)
                ],
                startPoint: .top,
                endPoint: .bottom
              )
            }
            .frame(width: baseWidth, height: baseHeight + pullDown)
            .clipped()
            .offset(y: -pullDown / 2)
          }
        }
        .overlay(alignment: .bottomLeading) {
          if isPlayingLivePreview {
            Button {
              isTrailerMuted.toggle()
            } label: {
              HStack(spacing: 6) {
                Image(systemName: isTrailerMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                Text(preview?.kind == .highlightClip ? "实况片花" : "实况预告")
              }
              .font(.caption.weight(.semibold))
              .foregroundStyle(.white)
              .padding(.horizontal, 10)
              .padding(.vertical, 6)
              .background(.black.opacity(0.46), in: Capsule())
              .overlay(Capsule().stroke(.white.opacity(0.22), lineWidth: 0.75))
            }
            .buttonStyle(.plain)
            .padding(.bottom, 18)
            .padding(.leading, 18)
          }
        }
        .foregroundStyle(.white)
        .environment(\.colorScheme, .dark)
      #endif
    }

    #if !os(tvOS)
    private var heroHeight: CGFloat {
      if typeSize.isAccessibilitySize { return 420 }
      if heightClass == .compact { return 290 }
      return widthClass == .regular ? 500 : 475
    }
    #endif
  }

  /// Centered or leading ClearLogo presentation falling back cleanly to editorial typography.
  public struct MediaEditorialTitleBlock<Logo: View>: View {
    let title: String
    let originalTitle: String?
    let centered: Bool
    let hasLogo: Bool
    let logo: Logo

    public init(
      title: String,
      originalTitle: String? = nil,
      centered: Bool = true,
      hasLogo: Bool = false,
      @ViewBuilder logo: () -> Logo
    ) {
      self.title = title
      self.originalTitle = originalTitle
      self.centered = centered
      self.hasLogo = hasLogo
      self.logo = logo()
    }

    public var body: some View {
      VStack(alignment: centered ? .center : .leading, spacing: 6) {
        if hasLogo {
          logo
            .accessibilityHidden(true)
            .frame(maxWidth: centered ? 290 : 420, maxHeight: logoMaxHeight, alignment: centered ? .center : .leading)
            .shadow(color: .black.opacity(0.55), radius: 14, y: 5)
        } else {
          Text(title)
            #if os(tvOS)
              .font(.system(size: 52, weight: .bold))
            #else
              .font(.system(size: 28, weight: .bold))
              .minimumScaleFactor(0.75)
            #endif
            .lineLimit(2)
            .multilineTextAlignment(centered ? .center : .leading)
            .foregroundStyle(.white)
            .shadow(color: .black.opacity(0.5), radius: 10, y: 3)
          if let originalTitle, !originalTitle.isEmpty,
             originalTitle.caseInsensitiveCompare(title) != .orderedSame {
            Text(originalTitle)
              #if os(tvOS)
                .font(.system(size: 24, weight: .medium))
              #else
                .font(.caption.weight(.medium))
              #endif
              .foregroundStyle(.white.opacity(0.76))
              .lineLimit(1)
          }
        }
      }
      .frame(maxWidth: .infinity, alignment: centered ? .center : .leading)
      .accessibilityElement(children: hasLogo ? .ignore : .combine)
      .accessibilityLabel(Text(title))
      .accessibilityAddTraits(.isHeader)
    }

    private var logoMaxHeight: CGFloat {
      #if os(tvOS)
      112
      #else
      82
      #endif
    }
  }

  extension MediaEditorialTitleBlock where Logo == EmptyView {
    public init(title: String, originalTitle: String? = nil, centered: Bool = true) {
      self.init(title: title, originalTitle: originalTitle, centered: centered) { EmptyView() }
    }
  }

  public struct MediaEditorialImageTitle: View {
    let title: String
    let originalTitle: String?
    let centered: Bool
    let image: Image?

    public init(title: String, originalTitle: String? = nil, centered: Bool = true, image: Image?) {
      self.title = title
      self.originalTitle = originalTitle
      self.centered = centered
      self.image = image
    }

    public var body: some View {
      MediaEditorialTitleBlock(title: title, originalTitle: originalTitle, centered: centered, hasLogo: image != nil) {
        image?.resizable().scaledToFit()
      }
    }
  }

  public struct MediaSeasonShortcutBar<Content: View>: View {
    let content: Content

    public init(@ViewBuilder content: () -> Content) { self.content = content() }

    public var body: some View {
      ScrollView(.horizontal, showsIndicators: false) {
        LazyHStack(spacing: 12) { content }
          #if os(tvOS)
          .padding(.vertical, 8)
          #endif
      }
      #if os(tvOS)
      .focusSection()
      #endif
    }
  }

  public struct MediaCinemaPlayLabel: View {
    let title: Text
    let subtitle: String?
    let isPreparing: Bool

    public init(_ title: Text, subtitle: String? = nil, isPreparing: Bool = false) {
      self.title = title
      self.subtitle = subtitle
      self.isPreparing = isPreparing
    }

    public var body: some View {
      #if os(tvOS)
        Label { title } icon: { Image(systemName: "play.fill") }
      #else
        HStack(spacing: 12) {
          ZStack {
            Circle().fill(Color.white).frame(width: 34, height: 34)
            if isPreparing {
              ProgressView().tint(.black)
            } else {
              Image(systemName: "play.fill").font(.system(size: 14, weight: .bold)).foregroundStyle(.black)
            }
          }
          .accessibilityHidden(true)
          VStack(alignment: .leading, spacing: 1) {
            title.font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.85)
            if let subtitle, !subtitle.isEmpty {
              Text(subtitle).font(.caption2).foregroundStyle(.white.opacity(0.76)).lineLimit(1)
            }
          }
          Spacer(minLength: 0)
        }
        .contentShape(Rectangle())
      #endif
    }
  }

  /// Single-line rating/year/genre summary + frosted glass spec badges (4K / HEVC / Size / Source).
  public struct MediaEditorialSpecStrip: View {
    let rating: Double?
    let yearOrDate: String?
    let duration: String?
    let genres: [String]
    let pills: [String]
    let centered: Bool

    public init(
      rating: Double? = nil,
      yearOrDate: String? = nil,
      duration: String? = nil,
      genres: [String] = [],
      pills: [String] = [],
      centered: Bool = true
    ) {
      self.rating = rating
      self.yearOrDate = yearOrDate
      self.duration = duration
      self.genres = genres
      self.pills = pills
      self.centered = centered
    }

    public var body: some View {
      VStack(alignment: centered ? .center : .leading, spacing: 10) {
        if hasTopLine {
          HStack(spacing: 8) {
            if let rating, rating.isFinite, rating > 0 {
              HStack(spacing: 4) {
                Image(systemName: "star.fill")
                  .foregroundStyle(.yellow)
                Text(String(format: "%.1f", rating))
                  .fontWeight(.semibold)
              }
            }
            if let yearOrDate, !yearOrDate.isEmpty {
              Text(yearOrDate)
            }
            if let duration, !duration.isEmpty {
              Text(duration)
            }
            if !genres.isEmpty {
              Text(genres.prefix(3).joined(separator: " / "))
                .lineLimit(1)
            }
          }
          #if os(tvOS)
            .font(.system(size: 24, weight: .medium))
          #else
            .font(.subheadline.weight(.medium))
          #endif
          .foregroundStyle(.white.opacity(0.90))
        }

        if !pills.isEmpty {
          MediaDetailFactFlow(spacing: 6, centered: centered) {
            ForEach(Array(pills.prefix(5).enumerated()), id: \.offset) { _, token in
              Text(token)
                #if os(tvOS)
                  .font(.system(size: 20, weight: .semibold))
                  .padding(.horizontal, 12)
                  .padding(.vertical, 6)
                #else
                  .font(.caption.weight(.semibold))
                  .padding(.horizontal, 10)
                  .padding(.vertical, 4)
                #endif
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .foregroundStyle(.white.opacity(0.95))
                .background(.white.opacity(0.14), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                .overlay(
                  RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .stroke(.white.opacity(0.22), lineWidth: 0.75)
                )
            }
          }
          .padding(.horizontal, 10)
          .padding(.vertical, 6)
          .background(.black.opacity(0.24), in: RoundedRectangle(cornerRadius: 16))
          .overlay(RoundedRectangle(cornerRadius: 16).stroke(.white.opacity(0.14), lineWidth: 0.75))
        }
      }
      .frame(maxWidth: .infinity, alignment: centered ? .center : .leading)
    }

    private var hasTopLine: Bool {
      (rating.map { $0.isFinite && $0 > 0 } ?? false) || !(yearOrDate ?? "").isEmpty || !(duration ?? "").isEmpty || !genres.isEmpty
    }
  }

  /// Frosted rounded-rectangle overview card preventing white/bright backdrop washout.
  public struct MediaFrostedOverviewCard<Content: View>: View {
    let content: Content
    public init(@ViewBuilder content: () -> Content) {
      self.content = content()
    }
    public var body: some View {
      content
        .padding(.horizontal, 22)
        .padding(.vertical, 16)
        .background(.black.opacity(0.42), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
          RoundedRectangle(cornerRadius: 16, style: .continuous)
            .stroke(.white.opacity(0.22), lineWidth: 1)
        )
    }
  }

  public struct MediaEditorialOverview: View {
    let text: String?
    let lines: Int?
    let title: Text

    public init(_ text: String?, lines: Int? = nil, title: Text = Text("影片简介")) {
      self.text = text
      self.lines = lines
      self.title = title
    }

    public var body: some View {
      if let overview = MediaDetailSummary.normalized(text) {
        #if os(tvOS)
          MediaFrostedOverviewCard { MediaDetailSummary(overview, lines: lines) }
        #else
          MediaDetailSection(title: title) { MediaDetailSummary(overview, lines: lines) }
        #endif
      }
    }
  }

  /// Technical data already returned by the source. Omit unavailable values.
  public struct MediaEditorialTechnicalDetails: View {
    let video: String?
    let audio: String?
    let files: MediaDetailFileProperties

    public init(video: String? = nil, audio: String? = nil, container: String? = nil, size: Int64? = nil) {
      self.video = MediaDetailSummary.normalized(video)
      self.audio = MediaDetailSummary.normalized(audio)
      files = MediaDetailFileProperties(container: container, size: size)
    }

    public var body: some View {
      if video != nil || audio != nil || files.hasValues {
        MediaDetailSection(title: Text("媒体规格")) {
          MediaDetailMetadataRows {
            if let video { MediaDetailMetadataRow(title: Text("视频"), value: video) }
            if let audio { MediaDetailMetadataRow(title: Text("音频"), value: audio) }
            files
          }
        }
      }
    }
  }

  /// High-contrast frosted/gradient primary Play CTA matching the editorial Hero & DS One TV pills.
  public struct MediaCinemaPrimaryButtonStyle: ButtonStyle {
    let accent: Color
    @Environment(\.isEnabled) private var enabled
    @Environment(\.isFocused) private var focused
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(accent: Color = .accentColor) {
      self.accent = accent
    }

    public func makeBody(configuration: Configuration) -> some View {
      #if os(tvOS)
        configuration.label
          .font(.system(size: 27, weight: .semibold))
          .frame(minWidth: 340, minHeight: 62)
          .padding(.horizontal, 34)
          .foregroundStyle(enabled ? (focused ? Color(red: 0.08, green: 0.08, blue: 0.10) : .white) : Color.secondary)
          .background(
            enabled
              ? AnyShapeStyle(
                  focused
                    ? AnyShapeStyle(Color.white)
                    : AnyShapeStyle(
                        LinearGradient(
                          colors: [accent, accent.opacity(0.72)],
                          startPoint: .leading,
                          endPoint: .trailing
                        )
                      )
                )
              : AnyShapeStyle(Color.gray.opacity(0.28)),
            in: Capsule()
          )
          .overlay(Capsule().stroke(.white.opacity(focused ? 0.95 : 0.28), lineWidth: focused ? 3 : 1))
          .scaleEffect(focused && !reduceMotion ? 1.04 : 1)
          .shadow(color: .black.opacity(focused ? 0.38 : 0.22), radius: 16, y: 8)
          .opacity(configuration.isPressed ? 0.82 : 1)
          .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: focused)
      #else
        configuration.label
          .font(.subheadline.weight(.semibold))
          .frame(maxWidth: .infinity, minHeight: 56)
          .padding(.horizontal, 16)
          .foregroundStyle(enabled ? .white : .white.opacity(0.45))
          .background(.white.opacity(enabled ? 0.16 : 0.08), in: Capsule())
          .overlay(Capsule().stroke(.white.opacity(enabled ? 0.26 : 0.12), lineWidth: 1))
          .opacity(configuration.isPressed ? 0.78 : 1)
      #endif
    }
  }

  /// Compact frosted glass square-rounded accessory button alongside the iOS primary Play pill.
  public struct MediaCinemaAuxButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    public init() {}
    public func makeBody(configuration: Configuration) -> some View {
      configuration.label
        .font(.caption.weight(.semibold))
        .frame(minWidth: 68, minHeight: 56)
        .padding(.horizontal, 12)
        .foregroundStyle(enabled ? .white : .white.opacity(0.45))
        .background(.white.opacity(0.14), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
          RoundedRectangle(cornerRadius: 18, style: .continuous)
            .stroke(.white.opacity(0.22), lineWidth: 0.85)
        )
        .opacity(configuration.isPressed ? 0.78 : 1)
    }
  }

  /// Uniform frosted glass circle icon button for secondary actions on both iOS and Apple TV.
  public struct MediaCinemaCircleIconStyle: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    @Environment(\.isFocused) private var focused
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
      #if os(tvOS)
        configuration.label
          .font(.system(size: 24, weight: .medium))
          .frame(width: 60, height: 60)
          .foregroundStyle(enabled ? (focused ? Color(red: 0.08, green: 0.08, blue: 0.10) : .white) : Color.secondary)
          .background(focused ? Color.white : Color.white.opacity(0.16), in: Circle())
          .overlay(Circle().stroke(.white.opacity(focused ? 0.96 : 0.26), lineWidth: focused ? 3 : 1))
          .scaleEffect(focused && !reduceMotion ? 1.08 : 1)
          .shadow(color: .black.opacity(focused ? 0.34 : 0.14), radius: 12, y: 6)
          .opacity(configuration.isPressed ? 0.8 : 1)
          .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: focused)
      #else
        configuration.label
          .font(.system(size: 16, weight: .semibold))
          .frame(width: 44, height: 44)
          .foregroundStyle(enabled ? .white : .white.opacity(0.4))
          .background(.white.opacity(0.15), in: Circle())
          .overlay(Circle().stroke(.white.opacity(0.22), lineWidth: 0.85))
          .opacity(configuration.isPressed ? 0.75 : 1)
      #endif
    }
  }

#endif
