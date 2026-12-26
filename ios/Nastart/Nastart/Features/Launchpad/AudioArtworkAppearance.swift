import SwiftUI
import UIKit
import UIKit.UIGestureRecognizerSubclass
import NetworkMedia

/// Resolves sidecar or folder-level album artwork filenames alongside audio files.
enum AudioFolderArtworkMatcher {
    static let supportedExtensions: Set<String> = ["jpg", "jpeg", "png", "webp", "heic"]
    private static let folderCoverNames = [
        "cover",
        "folder",
        "front",
        "album",
        "albumart",
        "artwork",
        "poster",
    ]

    struct Candidate {
        let filename: String
        let isDirectory: Bool

        init(filename: String, isDirectory: Bool = false) {
            self.filename = filename
            self.isDirectory = isDirectory
        }
    }

    static func bestMatchIndex<C: Collection>(
        in candidates: C,
        forTrackFilename trackFilename: String,
        filename: (C.Element) -> String,
        isDirectory: (C.Element) -> Bool
    ) -> C.Index? {
        let trackStem = URL(fileURLWithPath: trackFilename)
            .deletingPathExtension()
            .lastPathComponent
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()

        var fallbackFolderMatch: (rank: Int, index: C.Index)?
        for index in candidates.indices {
            let item = candidates[index]
            guard !isDirectory(item) else { continue }
            let name = filename(item)
            let url = URL(fileURLWithPath: name)
            let ext = url.pathExtension.lowercased()
            guard supportedExtensions.contains(ext) else { continue }
            let stem = url.deletingPathExtension().lastPathComponent
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .lowercased()
            if !trackStem.isEmpty, stem == trackStem {
                return index
            }
            if let rank = folderCoverNames.firstIndex(of: stem) {
                if fallbackFolderMatch == nil || rank < fallbackFolderMatch!.rank {
                    fallbackFolderMatch = (rank, index)
                }
            }
        }
        return fallbackFolderMatch?.index
    }
}

/// Ambient backdrop palette sampled from album artwork with safe dark contrast.
struct AudioArtworkPalette: Equatable {
    private let underlying: MediaAmbientPalette

    static let fallback = AudioArtworkPalette(
        primaryRed: 0.14,
        primaryGreen: 0.21,
        primaryBlue: 0.34,
        secondaryRed: 0.08,
        secondaryGreen: 0.11,
        secondaryBlue: 0.19
    )

    init(
        primaryRed: Double,
        primaryGreen: Double,
        primaryBlue: Double,
        secondaryRed: Double,
        secondaryGreen: Double,
        secondaryBlue: Double
    ) {
        self.underlying = MediaAmbientPalette(
            primaryRed: primaryRed,
            primaryGreen: primaryGreen,
            primaryBlue: primaryBlue,
            secondaryRed: secondaryRed,
            secondaryGreen: secondaryGreen,
            secondaryBlue: secondaryBlue
        )
    }

    private init(_ underlying: MediaAmbientPalette) {
        self.underlying = underlying
    }

    var primaryRed: Double { underlying.primaryRed }
    var primaryGreen: Double { underlying.primaryGreen }
    var primaryBlue: Double { underlying.primaryBlue }
    var secondaryRed: Double { underlying.secondaryRed }
    var secondaryGreen: Double { underlying.secondaryGreen }
    var secondaryBlue: Double { underlying.secondaryBlue }

    var primaryColor: Color { underlying.primaryColor }
    var secondaryColor: Color { underlying.secondaryColor }
    var accentGlow: Color { underlying.accentGlow }

    static func extract(from data: Data?) -> AudioArtworkPalette {
        guard let data, let image = UIImage(data: data) else { return .fallback }
        return extract(from: image)
    }

    static func extract(from image: UIImage?) -> AudioArtworkPalette {
        guard image?.cgImage != nil else { return .fallback }
        return AudioArtworkPalette(
            MediaAmbientPalette.extract(
                from: image,
                primaryMaxLuma: 0.42,
                secondaryMaxLuma: 0.24,
                favorLowerHalf: false
            )
        )
    }
}

// MARK: - DS One Audio Home Shared Components

struct AudioShelfHeader<Trailing: View>: View {
    let title: String
    let trailing: Trailing
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init(_ title: String, @ViewBuilder trailing: () -> Trailing = { EmptyView() }) {
        self.title = title
        self.trailing = trailing()
    }

    var body: some View {
        let titleView = Text(title)
            #if os(tvOS)
            .font(.system(size: 32, weight: .bold))
            #else
            .font(.title3.weight(.bold))
            #endif

        if dynamicTypeSize.isAccessibilitySize {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    titleView.fixedSize(horizontal: true, vertical: false)
                    Spacer(minLength: 8)
                    trailing.fixedSize(horizontal: true, vertical: false)
                }
                VStack(alignment: .leading, spacing: 8) {
                    titleView
                    trailing
                }
            }
        } else {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                titleView
                Spacer(minLength: 8)
                trailing
            }
        }
    }
}

#if !os(tvOS)
struct AudioHomeRoamButton: View {
    let accessibilityID: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label("专辑漫游", systemImage: "shuffle")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(AppTheme.accentText)
                .lineLimit(1)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .frame(minHeight: 40)
                .nastartCard(cornerRadius: 12)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(accessibilityID)
    }
}

struct AudioHomeSearchRow: View {
    let prompt: String
    let containerWidth: CGFloat
    var searchAccessibilityID: String? = nil
    var roamAccessibilityID: String? = nil
    let onTapSearch: () -> Void
    let onTapRoam: (() -> Void)?

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    static func showsInlineRoam(
        hasRoamAction: Bool,
        containerWidth: CGFloat,
        dynamicTypeSize: DynamicTypeSize
    ) -> Bool {
        hasRoamAction && !dynamicTypeSize.isAccessibilitySize && containerWidth >= 340
    }

    var body: some View {
        let inlineRoam = Self.showsInlineRoam(
            hasRoamAction: onTapRoam != nil,
            containerWidth: containerWidth,
            dynamicTypeSize: dynamicTypeSize
        )
        let fullRowSearch = !inlineRoam

        HStack(spacing: 10) {
            searchButton(fullRow: fullRowSearch)

            if inlineRoam, let onTapRoam {
                roamButton(action: onTapRoam)
            }
        }
    }

    @ViewBuilder
    private func searchButton(fullRow: Bool) -> some View {
        let button = Button(action: onTapSearch) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(AppTheme.accent)
                Text(prompt)
                    .font(.subheadline)
                    .foregroundStyle(DeviceInformationStyle.note)
                    .multilineTextAlignment(.leading)
                    .lineLimit(fullRow ? 2 : 1)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, fullRow ? 10 : 8)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
            .nastartCard(cornerRadius: 14)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(prompt)

        if let searchAccessibilityID {
            button.accessibilityIdentifier(searchAccessibilityID)
        } else {
            button
        }
    }

    @ViewBuilder
    private func roamButton(action: @escaping () -> Void) -> some View {
        let button = Button(action: action) {
            Label("专辑漫游", systemImage: "shuffle")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(AppTheme.accentText)
                .lineLimit(1)
                .padding(.horizontal, 14)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
                .nastartCard(cornerRadius: 14)
        }
        .buttonStyle(.plain)

        if let roamAccessibilityID {
            button.accessibilityIdentifier(roamAccessibilityID)
        } else {
            button
        }
    }
}

enum FeaturedAlbumInteraction {
    static let tapTolerance: CGFloat = 8
    static let pageThreshold: CGFloat = 56

    static func isWithinTapTolerance(start: CGPoint, point: CGPoint) -> Bool {
        hypot(point.x - start.x, point.y - start.y) <= tapTolerance
    }

    static func pageDirection(translation: CGFloat) -> Int? {
        guard abs(translation) >= pageThreshold else { return nil }
        return translation < 0 ? 1 : -1
    }

    static func nextBatchItem(from index: Int, count: Int) -> Int {
        guard count > 1 else { return index }
        return (index + (count >= 4 ? 3 : 1)) % count
    }
}

struct AudioFeaturedAlbumCarousel<Item: Identifiable, Artwork: View>: View {
    let items: [Item]
    let title: (Item) -> String
    let subtitle: (Item) -> String?
    @ViewBuilder let artwork: (Item) -> Artwork
    let onOpen: (Item) -> Void
    var onFeatured: ((Item) -> Void)? = nil

    var compact = false

    private var coverSize: CGFloat { compact ? 112 : 184 }
    private var previewSize: CGFloat { compact ? 88 : 126 }
    private var previewOffset: CGFloat { compact ? 94 : 118 }
    private var artworkOffset: CGFloat { compact ? 0 : -7 }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var selectedIndex = 0
    @State private var dragOffset: CGFloat = 0

    private var safeIndex: Int {
        guard !items.isEmpty else { return 0 }
        return max(0, min(selectedIndex, items.count - 1))
    }

    var body: some View {
        if items.isEmpty {
            EmptyView()
        } else {
            let centerItem = items[safeIndex]
            let prevIndex = items.count > 1 ? (safeIndex - 1 + items.count) % items.count : nil
            let nextIndex = items.count > 1 ? (safeIndex + 1) % items.count : nil

            VStack(spacing: compact ? 6 : 14) {
                AudioShelfHeader("推荐专辑") {
                    if items.count > 1 {
                        Button {
                            select(FeaturedAlbumInteraction.nextBatchItem(from: safeIndex, count: items.count))
                        } label: {
                            Label("换一批", systemImage: "shuffle")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(AppTheme.accentText)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(AppTheme.accent.opacity(0.12), in: Capsule())
                                .frame(minHeight: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("audio.featured.next_batch")
                    }
                }

                ZStack {
                    if let prevIndex, prevIndex != safeIndex {
                        Button {
                            select(prevIndex)
                        } label: {
                            artwork(items[prevIndex])
                                .frame(width: previewSize, height: previewSize)
                                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                                .opacity(0.62)
                        }
                        .buttonStyle(.plain)
                        .offset(x: -previewOffset)
                        .accessibilityHidden(true)
                    }

                    if let nextIndex, nextIndex != safeIndex, nextIndex != prevIndex {
                        Button {
                            select(nextIndex)
                        } label: {
                            artwork(items[nextIndex])
                                .frame(width: previewSize, height: previewSize)
                                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                                .opacity(0.62)
                        }
                        .buttonStyle(.plain)
                        .offset(x: previewOffset)
                        .accessibilityHidden(true)
                    }

                    ZStack(alignment: .trailing) {
                        if !compact {
                            Circle()
                                .fill(RadialGradient(colors: [Color.black.opacity(0.88), Color(white: 0.14), Color.black.opacity(0.94)],
                                                     center: .center, startRadius: 16, endRadius: 88))
                                .frame(width: 166, height: 166)
                                .overlay(Circle().stroke(.white.opacity(0.14), lineWidth: 1))
                                .offset(x: 18)
                        }

                        artwork(centerItem)
                            .frame(width: coverSize, height: coverSize)
                            .background(Color(uiColor: .secondarySystemGroupedBackground))
                            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 20).stroke(.white.opacity(0.16), lineWidth: 0.85))
                            .shadow(color: .black.opacity(0.24), radius: 18, y: 8)
                    }
                    .padding(.trailing, compact ? 0 : 14)
                    .accessibilityHidden(true)
                    .allowsHitTesting(false)
                }
                .offset(x: dragOffset)
                .frame(maxWidth: .infinity)
                .frame(height: compact ? 122 : 196)
                .overlay {
                    FeaturedAlbumGestureSurface(title: title(centerItem), allowsPaging: items.count > 1,
                        open: { onOpen(centerItem) },
                        page: { direction in
                            select((safeIndex + direction + items.count) % items.count)
                        },
                        move: { translation in
                            dragOffset = translation
                        },
                        settle: { translation in
                            if let direction = FeaturedAlbumInteraction.pageDirection(translation: translation),
                               items.count > 1 {
                                select((safeIndex + direction + items.count) % items.count)
                            } else {
                                select(safeIndex)
                            }
                        })
                    .frame(width: coverSize, height: coverSize)
                    .offset(x: artworkOffset)
                }
                .clipped()

                Button {
                    onOpen(centerItem)
                } label: {
                    VStack(spacing: 3) {
                        Text(title(centerItem))
                            .font(.headline.weight(.bold))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                        if !compact, let sub = subtitle(centerItem), !sub.isEmpty {
                            Text(sub)
                                .font(.subheadline)
                                .foregroundStyle(DeviceInformationStyle.note)
                                .lineLimit(1)
                        }
                    }
                    .padding(.horizontal, 12)
                }
                .buttonStyle(.plain)
            }
            .onAppear { onFeatured?(centerItem) }
            .onChange(of: centerItem.id) { _ in onFeatured?(centerItem) }
            .onChange(of: items.count) { newCount in
                if newCount == 0 {
                    selectedIndex = 0
                } else if selectedIndex >= newCount {
                    selectedIndex = 0
                }
            }
        }
    }

    private func select(_ index: Int) {
        withAnimation(reduceMotion ? nil : .spring(response: 0.34, dampingFraction: 0.86)) {
            selectedIndex = index
            dragOffset = 0
        }
    }
}

/// Keeps vertical movement available for the enclosing ScrollView.
struct FeaturedAlbumGestureSurface: UIViewRepresentable {
    let title: String
    let allowsPaging: Bool
    let open: () -> Void
    let page: (Int) -> Void
    let move: (CGFloat) -> Void
    let settle: (CGFloat) -> Void

    func makeUIView(context: Context) -> HitSurface {
        let view = HitSurface()
        view.isAccessibilityElement = true
        view.accessibilityTraits = .button
        view.accessibilityIdentifier = "audio.featured.cover"
        let pan = FeaturedAlbumPanRecognizer(target: context.coordinator, action: #selector(Coordinator.panCover(_:)))
        pan.maximumNumberOfTouches = 1
        pan.delegate = context.coordinator
        let tap = FeaturedAlbumTouchTapRecognizer(target: context.coordinator, action: #selector(Coordinator.openAlbum))
        tap.cancelsTouchesInView = false
        tap.require(toFail: pan)
        view.addGestureRecognizer(pan)
        view.addGestureRecognizer(tap)
        return view
    }

    func updateUIView(_ view: HitSurface, context: Context) {
        let coordinator = context.coordinator
        coordinator.surface = self
        view.configure(title: title, open: open, page: allowsPaging ? { coordinator.surface.page($0) } : nil)
    }

    final class HitSurface: UIView {
        private var open: (() -> Void)?

        func configure(title: String, open: @escaping () -> Void, page: ((Int) -> Void)?) {
            self.open = open
            accessibilityLabel = title
            accessibilityCustomActions = page.map { page in
                [
                    UIAccessibilityCustomAction(name: NSLocalizedString("audio.featured.previous", comment: "")) { _ in
                        page(-1)
                        return true
                    },
                    UIAccessibilityCustomAction(name: NSLocalizedString("audio.featured.next", comment: "")) { _ in
                        page(1)
                        return true
                    }
                ]
            }
        }

        override func accessibilityActivate() -> Bool {
            guard let open else { return false }
            open()
            return true
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator(surface: self) }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var surface: FeaturedAlbumGestureSurface

        init(surface: FeaturedAlbumGestureSurface) { self.surface = surface }

        @objc func openAlbum() { surface.open() }

        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            guard surface.allowsPaging, let pan = gestureRecognizer as? FeaturedAlbumPanRecognizer else { return false }
            let delta = pan.displacement
            return abs(delta.x) > abs(delta.y) * 1.25
        }

        @objc fileprivate func panCover(_ pan: FeaturedAlbumPanRecognizer) {
            let x = pan.displacement.x
            switch pan.state {
            case .began, .changed: surface.move(x)
            case .ended: surface.settle(x)
            case .cancelled, .failed: surface.settle(0)
            default: break
            }
        }
    }
}

/// Measures the swipe from touch-down, including displacement before UIKit recognizes its pan.
private final class FeaturedAlbumPanRecognizer: UIPanGestureRecognizer {
    private var firstPoint: CGPoint?
    private var latestPoint: CGPoint?

    var displacement: CGPoint {
        guard let firstPoint, let latestPoint else { return .zero }
        return CGPoint(x: latestPoint.x - firstPoint.x, y: latestPoint.y - firstPoint.y)
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        let point = touches.first?.location(in: view)
        if firstPoint == nil { firstPoint = point }
        latestPoint = point
        super.touchesBegan(touches, with: event)
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
        latestPoint = touches.first?.location(in: view)
        super.touchesMoved(touches, with: event)
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
        latestPoint = touches.first?.location(in: view)
        super.touchesEnded(touches, with: event)
    }

    override func reset() {
        super.reset()
        firstPoint = nil
        latestPoint = nil
    }
}

/// Checks the entire touch path independently of UIKit's pan recognition threshold,
/// rejecting touches while the scroll view is dragging or decelerating (stop/reverse flick).
final class FeaturedAlbumTouchTapRecognizer: UIGestureRecognizer {
    weak var scrollView: UIScrollView?
    private var initialPoint: CGPoint?

    static func shouldRejectTouch(in scrollView: UIScrollView?) -> Bool {
        scrollView?.isDragging == true || scrollView?.isDecelerating == true
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        if Self.shouldRejectTouch(in: scrollView) {
            state = .failed
            return
        }
        guard initialPoint == nil, touches.count == 1, let touch = touches.first else {
            state = .failed
            return
        }
        initialPoint = touch.location(in: view)
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
        if !isWithinTolerance(touches) { state = .failed }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
        state = isWithinTolerance(touches) ? .recognized : .failed
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {
        state = .failed
    }

    override func reset() {
        super.reset()
        initialPoint = nil
    }

    private func isWithinTolerance(_ touches: Set<UITouch>) -> Bool {
        state == .possible && initialPoint.map { initialPoint in
            touches.count == 1 && touches.allSatisfy {
                FeaturedAlbumInteraction.isWithinTapTolerance(start: initialPoint, point: $0.location(in: view))
            }
        } == true
    }
}

/// Uses the scroll view's projected offset and native deceleration. A small, slow drag stays on its original album.
enum AudioDiscoverySnap {
    static func offset(start: CGFloat, current: CGFloat, projected: CGFloat, velocity: CGFloat,
                       stride: CGFloat, limit: CGFloat) -> CGFloat {
        guard stride > 0 else { return 0 }
        let shortDrag = abs(current - start) < 28 && abs(velocity) < 0.30
        let proposed = shortDrag ? start : projected
        return min(max(0, (proposed / stride).rounded() * stride), max(0, limit))
    }
}

struct AudioStationDiscoveryShelf<Artwork: View>: UIViewRepresentable {
    let albums: [AudioStationAlbum]
    let authorization: UUID
    let cardSize: CGSize
    let title: (AudioStationAlbum) -> String
    let subtitle: (AudioStationAlbum) -> String?
    let artwork: (AudioStationAlbum) -> Artwork
    let open: (AudioStationAlbum) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var textSize
    @Environment(\.colorScheme) private var colorScheme

    private let spacing: CGFloat = 14

    func makeCoordinator() -> Coordinator { Coordinator(shelf: self) }

    func makeUIView(context: Context) -> ShelfCollectionView {
        let layout = UICollectionViewFlowLayout()
        layout.scrollDirection = .horizontal
        layout.minimumLineSpacing = spacing
        layout.itemSize = cardSize
        let collection = ShelfCollectionView(frame: .zero, collectionViewLayout: layout)
        collection.backgroundColor = .clear
        collection.showsHorizontalScrollIndicator = false
        collection.contentInsetAdjustmentBehavior = .never
        collection.isDirectionalLockEnabled = true
        collection.decelerationRate = .fast
        collection.allowsSelection = false
        collection.accessibilityIdentifier = "audio.discovery.shelf"
        collection.dataSource = context.coordinator
        collection.delegate = context.coordinator
        collection.register(AlbumCell.self, forCellWithReuseIdentifier: "Album")
        let tap = FeaturedAlbumTouchTapRecognizer(target: context.coordinator, action: #selector(Coordinator.tap(_:)))
        tap.scrollView = collection
        tap.cancelsTouchesInView = false
        tap.require(toFail: collection.panGestureRecognizer)
        collection.addGestureRecognizer(tap)
        collection.decelerationRate = .normal
        collection.shouldGroupAccessibilityChildren = true
        collection.moveAlbum = { [weak collection, weak coordinator = context.coordinator] delta in
            guard let collection, let coordinator else { return false }
            return coordinator.move(delta, in: collection)
        }
        return collection
    }

    func updateUIView(_ collection: ShelfCollectionView, context: Context) {
        context.coordinator.update(self, in: collection)
    }

    final class ShelfCollectionView: UICollectionView {
        var moveAlbum: ((Int) -> Bool)?

        override func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            if gestureRecognizer === panGestureRecognizer {
                let velocity = panGestureRecognizer.velocity(in: self)
                if abs(velocity.y) >= abs(velocity.x) { return false }
            }
            return super.gestureRecognizerShouldBegin(gestureRecognizer)
        }

        override func accessibilityScroll(_ direction: UIAccessibilityScrollDirection) -> Bool {
            switch direction {
            case .left: return moveAlbum?(1) ?? false
            case .right: return moveAlbum?(-1) ?? false
            default: return super.accessibilityScroll(direction)
            }
        }
    }

    final class AlbumCell: UICollectionViewCell {
        var openAlbum: (() -> Void)?

        override func accessibilityActivate() -> Bool {
            guard let openAlbum else { return false }
            openAlbum()
            return true
        }

        func configureAccessibilityPresentation() {
            layer.cornerRadius = 12
            layer.borderWidth = 0
            layer.borderColor = nil
            accessibilityTraits = [.button]
        }
    }

    final class Coordinator: NSObject, UICollectionViewDataSource, UICollectionViewDelegateFlowLayout {
        var shelf: AudioStationDiscoveryShelf
        private var currentVoiceOverIndex = 0

        init(shelf: AudioStationDiscoveryShelf) {
            self.shelf = shelf
        }

        func update(_ newShelf: AudioStationDiscoveryShelf, in collection: UICollectionView) {
            let changedAuthorization = shelf.authorization != newShelf.authorization
            let changedItems = shelf.albums != newShelf.albums || changedAuthorization
            let resized = shelf.cardSize != newShelf.cardSize
            let changedAppearance = shelf.textSize != newShelf.textSize || shelf.colorScheme != newShelf.colorScheme
            if changedAuthorization { currentVoiceOverIndex = 0 }
            shelf = newShelf
            guard changedItems || resized || changedAppearance else { return }
            if let layout = collection.collectionViewLayout as? UICollectionViewFlowLayout, resized {
                layout.itemSize = shelf.cardSize
                layout.invalidateLayout()
            }
            collection.reloadData()
            collection.layoutIfNeeded()
            if changedAuthorization {
                collection.setContentOffset(.zero, animated: false)
            }
        }

        func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
            shelf.albums.count
        }

        func collectionView(_ collection: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
            let cell = collection.dequeueReusableCell(withReuseIdentifier: "Album", for: indexPath) as! AlbumCell
            let album = shelf.albums[indexPath.item]
            let title = shelf.title(album)
            let subtitle = shelf.subtitle(album)
            let cover = shelf.artwork(album)
            let size = shelf.cardSize
            let textSize = shelf.textSize
            let colorScheme = shelf.colorScheme
            cell.contentConfiguration = UIHostingConfiguration {
                VStack(alignment: .leading, spacing: 4) {
                    cover
                        .frame(width: size.width - 12, height: size.width - 12)
                        .clipped()
                    Text(title)
                        .font(.caption.weight(.semibold))
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                    if let subtitle, !subtitle.isEmpty {
                        Text(subtitle)
                            .font(.caption2)
                            .foregroundStyle(DeviceInformationStyle.note)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                }
                .id(album.id)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .padding(6)
                .environment(\.dynamicTypeSize, textSize)
                .environment(\.colorScheme, colorScheme)
                .accessibilityHidden(true)
            }
            .margins(.all, 0)
            cell.isAccessibilityElement = true
            cell.accessibilityIdentifier = "audio.discovery.album." + album.id
            cell.accessibilityLabel = [title, subtitle].compactMap { $0 }.joined(separator: ", ")
            cell.configureAccessibilityPresentation()
            cell.openAlbum = { [weak self] in
                guard let self, let current = shelf.albums.first(where: { $0.id == album.id }) else { return }
                shelf.open(current)
            }
            cell.accessibilityCustomActions = [
                (-1, "audio.featured.previous"), (1, "audio.featured.next")
            ].compactMap { delta, label in
                let targetIndex = indexPath.item + delta
                guard shelf.albums.indices.contains(targetIndex) else { return nil }
                return UIAccessibilityCustomAction(name: NSLocalizedString(label, comment: "")) { [weak self, weak collection] _ in
                    guard let self, let collection else { return false }
                    return seek(targetIndex, in: collection)
                }
            }
            return cell
        }

        @objc fileprivate func tap(_ recognizer: UIGestureRecognizer) {
            guard let collection = recognizer.view as? UICollectionView,
                  !collection.isDragging, !collection.isDecelerating,
                  let index = collection.indexPathForItem(at: recognizer.location(in: collection))?.item,
                  shelf.albums.indices.contains(index) else { return }
            currentVoiceOverIndex = index
            shelf.open(shelf.albums[index])
        }

        func move(_ delta: Int, in collection: UICollectionView) -> Bool {
            let anchor = shelf.albums.indices.contains(currentVoiceOverIndex) ? currentVoiceOverIndex : 0
            return seek(anchor + delta, in: collection)
        }

        private func seek(_ index: Int, in collection: UICollectionView) -> Bool {
            guard shelf.albums.indices.contains(index) else { return false }
            currentVoiceOverIndex = index
            // VoiceOver needs the destination cell to exist when it moves focus to it.
            let animated = !shelf.reduceMotion && !UIAccessibility.isVoiceOverRunning
            collection.scrollToItem(at: IndexPath(item: index, section: 0), at: .centeredHorizontally, animated: animated)
            collection.layoutIfNeeded()
            if UIAccessibility.isVoiceOverRunning {
                UIAccessibility.post(notification: .layoutChanged,
                    argument: collection.cellForItem(at: IndexPath(item: index, section: 0)))
            }
            return true
        }
    }
}

struct AudioStatTileCard: View {
    let title: String
    let countText: String
    let symbol: String
    let accent: Color

    var body: some View {
        VStack(spacing: 5) {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(accent)
                .frame(width: 28, height: 28)
                .background(accent.opacity(0.14), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text(countText)
                .font(.caption2.weight(.medium).monospacedDigit())
                .foregroundStyle(DeviceInformationStyle.note)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 9)
        .padding(.horizontal, 6)
        .nastartCard(cornerRadius: 14)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title)，\(countText)")
    }
}

struct AudioVinylAlbumShelfCard<Artwork: View>: View {
    let title: String
    let subtitle: String?
    var fillWidth: Bool = false
    @ViewBuilder let artwork: () -> Artwork
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let isAccessibility = dynamicTypeSize.isAccessibilitySize
        VStack(alignment: .leading, spacing: 8) {
            ZStack(alignment: .trailing) {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [Color.black.opacity(0.85), Color(white: 0.16), Color.black.opacity(0.92)],
                            center: .center,
                            startRadius: 10,
                            endRadius: 62
                        )
                    )
                    .frame(width: 118, height: 118)
                    .overlay(Circle().stroke(.white.opacity(0.12), lineWidth: 0.8))
                    .offset(x: 11)

                artwork()
                    .frame(width: 132, height: 132)
                    .background(Color(uiColor: .secondarySystemGroupedBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(.white.opacity(0.12), lineWidth: 0.75)
                    )
            }
            .padding(.trailing, 11)

            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.primary)
                .lineLimit(isAccessibility ? 2 : 1)
                .fixedSize(horizontal: false, vertical: true)
            if let subtitle, !subtitle.isEmpty {
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(DeviceInformationStyle.note)
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: fillWidth ? .infinity : (isAccessibility ? 164 : 144), alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

struct AudioPlaylistShelfCard<Artwork: View>: View {
    let title: String
    let subtitle: String?
    @ViewBuilder let artwork: () -> Artwork
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let isAccessibility = dynamicTypeSize.isAccessibilitySize
        VStack(alignment: .leading, spacing: 8) {
            artwork()
                .frame(width: 124, height: 124)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(.white.opacity(0.12), lineWidth: 0.75)
                )
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.primary)
                .lineLimit(isAccessibility ? 2 : 1)
                .fixedSize(horizontal: false, vertical: true)
            if let subtitle, !subtitle.isEmpty {
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(DeviceInformationStyle.note)
                    .lineLimit(1)
            }
        }
        .frame(width: isAccessibility ? 148 : 124, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Shared Audio Library Home Showcase Blocks

struct AudioHomeCategoryTileItem: Identifiable {
    let id: String
    let title: String
    let countText: String
    let symbol: String
    let accent: Color
    let accessibilityID: String
    let destination: AnyView
}

struct AudioPlaylistCollageArtwork<Item: Hashable, Artwork: View, Placeholder: View>: View {
    let items: [Item]
    @ViewBuilder let itemArtwork: (Item) -> Artwork
    @ViewBuilder let placeholder: () -> Placeholder

    var body: some View {
        let limited = Array(items.prefix(4))
        Group {
            if limited.isEmpty {
                placeholder()
            } else if limited.count == 1 {
                itemArtwork(limited[0])
            } else {
                GeometryReader { proxy in
                    let halfW = max(1, (proxy.size.width - 2) / 2)
                    let halfH = max(1, (proxy.size.height - 2) / 2)
                    VStack(spacing: 2) {
                        HStack(spacing: 2) {
                            itemArtwork(limited[0])
                                .frame(width: halfW, height: halfH)
                                .clipped()
                            itemArtwork(limited[1])
                                .frame(width: halfW, height: halfH)
                                .clipped()
                        }
                        HStack(spacing: 2) {
                            if limited.count >= 3 {
                                itemArtwork(limited[2])
                                    .frame(width: halfW, height: halfH)
                                    .clipped()
                            } else {
                                itemArtwork(limited[1])
                                    .frame(width: halfW, height: halfH)
                                    .clipped()
                            }
                            if limited.count >= 4 {
                                itemArtwork(limited[3])
                                    .frame(width: halfW, height: halfH)
                                    .clipped()
                            } else {
                                itemArtwork(limited[0])
                                    .frame(width: halfW, height: halfH)
                                    .clipped()
                            }
                        }
                    }
                }
            }
        }
        .accessibilityHidden(true)
    }
}

struct AudioHomeQuickAccessGrid: View {
    let items: [AudioHomeCategoryTileItem]
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let columnCount = (dynamicTypeSize.isAccessibilitySize || items.count <= 1) ? 1 : 2
        let quickColumns = Array(repeating: GridItem(.flexible(), spacing: 10), count: columnCount)
        LazyVGrid(columns: quickColumns, spacing: 10) {
            ForEach(items) { item in
                NavigationLink {
                    item.destination
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: item.symbol)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(item.accent)
                            .frame(width: 28, height: 28)
                            .background(item.accent.opacity(0.14), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        VStack(alignment: .leading, spacing: 1) {
                            Text(item.title)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.primary)
                                .lineLimit(dynamicTypeSize.isAccessibilitySize ? 2 : 1)
                            Text(item.countText)
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(DeviceInformationStyle.note)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 4)
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .accessibilityHidden(true)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .frame(minHeight: 48)
                    .contentShape(Rectangle())
                    .nastartCard(cornerRadius: 12)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier(item.accessibilityID)
                .accessibilityElement(children: .combine)
            }
        }
    }
}

struct AudioHomeCompactCategorySection: View {
    let items: [AudioHomeCategoryTileItem]
    var quickAccessItems: [AudioHomeCategoryTileItem] = []
    let dedicatedFolderItem: AudioHomeCategoryTileItem?
    let containerWidth: CGFloat
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let isWide = containerWidth >= 680 && !dynamicTypeSize.isAccessibilitySize
        let allItems = isWide ? (items + (dedicatedFolderItem.map { [$0] } ?? [])) : items
        let columnCount: Int = {
            if dynamicTypeSize.isAccessibilitySize || containerWidth < 340 { return 2 }
            return isWide ? max(4, allItems.count) : 4
        }()
        let columns = Array(repeating: GridItem(.flexible(), spacing: 10), count: columnCount)

        VStack(alignment: .leading, spacing: 10) {
            LazyVGrid(columns: columns, spacing: 10) {
                ForEach(allItems) { item in
                    NavigationLink {
                        item.destination
                    } label: {
                        AudioStatTileCard(
                            title: item.title,
                            countText: item.countText,
                            symbol: item.symbol,
                            accent: item.accent
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier(item.accessibilityID)
                }
            }

            if !quickAccessItems.isEmpty, !dynamicTypeSize.isAccessibilitySize {
                AudioHomeQuickAccessGrid(items: quickAccessItems)
            }

            if !isWide, let folder = dedicatedFolderItem {
                let stackFolderSubtitle = dynamicTypeSize.isAccessibilitySize || containerWidth < 340
                NavigationLink {
                    folder.destination
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: folder.symbol)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(folder.accent)
                            .frame(width: 24)
                        if stackFolderSubtitle {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(folder.title)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.primary)
                                Text("按目录直读")
                                    .font(.caption)
                                    .foregroundStyle(DeviceInformationStyle.note)
                            }
                        } else {
                            Text(folder.title)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.primary)
                            Text("按目录直读")
                                .font(.caption)
                                .foregroundStyle(DeviceInformationStyle.note)
                        }
                        Spacer(minLength: 6)
                        if !folder.countText.isEmpty {
                            Text(folder.countText)
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(DeviceInformationStyle.note)
                        }
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .accessibilityHidden(true)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                    .nastartCard(cornerRadius: 12)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier(folder.accessibilityID)
                .accessibilityElement(children: .combine)
            }
        }
    }
}

struct AudioRealAlbumsShowcase<Item: Identifiable, AllDestination: View, CardDestination: View, Artwork: View, SortAccessory: View>: View {
    let albums: [Item]
    let isLoading: Bool
    let containerWidth: CGFloat
    let allAlbumsAccessibilityID: String
    let albumAccessibilityID: (Item) -> String
    let title: (Item) -> String
    let subtitle: (Item) -> String?
    @ViewBuilder let allDestination: () -> AllDestination
    @ViewBuilder let cardDestination: (Item) -> CardDestination
    @ViewBuilder let artwork: (Item) -> Artwork
    @ViewBuilder let sortAccessory: () -> SortAccessory

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            AudioShelfHeader("真实专辑") {
                NavigationLink {
                    allDestination()
                } label: {
                    Text("全部")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AppTheme.accentText)
                        .frame(minHeight: 32)
                        .contentShape(Rectangle())
                }
                .accessibilityIdentifier(allAlbumsAccessibilityID)
            }

            sortAccessory()

            if isLoading && albums.isEmpty {
                ProgressView("正在加载专辑...")
                    .frame(maxWidth: .infinity, minHeight: 120)
            } else if albums.isEmpty {
                Text("暂无专辑")
                    .font(.subheadline)
                    .foregroundStyle(DeviceInformationStyle.note)
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .nastartSurface()
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            } else if containerWidth >= 680 && !dynamicTypeSize.isAccessibilitySize {
                let columns = [GridItem(.adaptive(minimum: 152, maximum: 192), spacing: 16)]
                LazyVGrid(columns: columns, alignment: .leading, spacing: 16) {
                    ForEach(Array(albums.prefix(12))) { album in
                        NavigationLink {
                            cardDestination(album)
                        } label: {
                            AudioVinylAlbumShelfCard(
                                title: title(album),
                                subtitle: subtitle(album),
                                fillWidth: true
                            ) {
                                artwork(album)
                            }
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier(albumAccessibilityID(album))
                    }
                }
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: 14) {
                        ForEach(Array(albums.prefix(16))) { album in
                            NavigationLink {
                                cardDestination(album)
                            } label: {
                                AudioVinylAlbumShelfCard(
                                    title: title(album),
                                    subtitle: subtitle(album)
                                ) {
                                    artwork(album)
                                }
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier(albumAccessibilityID(album))
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
        }
    }
}

struct AudioHomePlaylistsShowcase<Item: Identifiable, AllDestination: View, CardDestination: View, Artwork: View>: View {
    let playlists: [Item]
    let isLoading: Bool
    let allPlaylistsAccessibilityID: String
    let playlistAccessibilityID: (Item) -> String
    let title: (Item) -> String
    let subtitle: (Item) -> String?
    @ViewBuilder let allDestination: () -> AllDestination
    @ViewBuilder let cardDestination: (Item) -> CardDestination
    @ViewBuilder let artwork: (Item) -> Artwork

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            AudioShelfHeader("我的歌单") {
                NavigationLink {
                    allDestination()
                } label: {
                    Text("全部")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AppTheme.accentText)
                        .frame(minHeight: 32)
                        .contentShape(Rectangle())
                }
                .accessibilityIdentifier(allPlaylistsAccessibilityID)
            }

            if playlists.isEmpty {
                Text(isLoading ? "正在加载歌单..." : "暂无歌单")
                    .font(.subheadline)
                    .foregroundStyle(DeviceInformationStyle.note)
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .nastartSurface()
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: 14) {
                        ForEach(Array(playlists.prefix(12))) { playlist in
                            NavigationLink {
                                cardDestination(playlist)
                            } label: {
                                AudioPlaylistShelfCard(
                                    title: title(playlist),
                                    subtitle: subtitle(playlist)
                                ) {
                                    artwork(playlist)
                                }
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier(playlistAccessibilityID(playlist))
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
        }
    }
}
#endif
