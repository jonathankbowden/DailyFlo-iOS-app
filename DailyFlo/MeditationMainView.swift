//
//  MeditationMainView.swift
//  DailyFlo
//
//  Created by Jonathan Bowden on 2/3/26.
//

import SwiftUI

// MARK: - Meditation Duration
enum MeditationDuration: Int, CaseIterable, Identifiable {
    case five = 5
    case ten = 10
    case sixty = 60

    var id: Int { rawValue }

    var displayText: String {
        "\(rawValue) MIN"
    }

    var seconds: Int {
        rawValue * 60
    }
}

// MARK: - Meditation Session
//
// A theme. Each session ships ONE looping audio track (its `_05min` MP3 or
// a synth fallback). Duration is no longer a per-session property — the
// user picks the session length at runtime via the 5/10/60 tab on the
// main view, and the player times out and fades the loop at that mark.
struct MeditationSession: Identifiable {
    let id = UUID()
    let title: String
    let phase: CyclePhase
    /// Displayed background. By convention the `_a` variant of the theme.
    let imageName: String
    /// All three theme variants (`_a`/`_b`/`_c`), wired for the future
    /// collectible gallery. The active surface uses `imageName` (== `_a`).
    let collectibleImages: [String]
    /// Bundled MP3 looped during the session — one loop per theme today. `nil`
    /// falls back to the `AmbientAudioEngine` synth for `ambientSound`.
    let audioFileName: String?
    /// Supabase Storage paths for the streamed track, **per duration slot**.
    /// Empty today — streaming lands tomorrow; until then playback uses
    /// `audioFileName` / the synth. Keyed by duration so the 5/10/60 slots can
    /// each point at their own object (a longer track for 60 min, etc.).
    var audioPaths: [MeditationDuration: String] = [:]
    /// Synth fallback used when `audioFileName` is `nil`.
    var ambientSound: AmbientSoundType = .warmDrone
    var isFavorite: Bool = false
}

// MARK: - Player Request
//
// Atomic carrier for the data the player needs. Bundling session + duration
// into a single Identifiable item used by `.fullScreenCover(item:)` keeps
// them in lock-step at present time — previously two separate @State
// properties (selectedSession + activeDuration) were read inside the
// cover's content closure, and SwiftUI's update batching let the cover
// present with last frame's `activeDuration` (always .five), so tapping
// a card on the 15 or 60 tab still opened the 5-min variant.
struct PlayerRequest: Identifiable {
    let id = UUID()
    let session: MeditationSession
    let duration: MeditationDuration
}

// MARK: - Main Meditation View
struct MeditationMainView: View {
    @State private var selectedDuration: MeditationDuration = .five
    /// Atomic carrier for the player presentation. Setting this triggers
    /// the cover; the cover reads session + duration from the same struct
    /// instance so they can't drift.
    @State private var playerRequest: PlayerRequest?
    @State private var hasAppeared = false
    /// Shuffle: the themes still to come in the current round at each length
    /// (by title, because session ids change on every catalog load).
    @State private var shuffleBags: [MeditationDuration: [String]] = [:]
    /// The theme the shuffle button opened last, so a new round never starts
    /// with the one that just played.
    @State private var lastShuffledTitle: String?
    #if DEBUG
    @State private var didRunShuffleCheck = false
    #endif

    // MARK: - Carousel geometry (Summer-2026-Build Figma node 3:4144, 414pt frame)
    //
    // Each column shows ~9pt of the neighbouring column at its edge,
    // separated by a 24pt gutter. Side margin = peek + gutter so the
    // middle column peeks symmetrically on both sides; first/last
    // columns show empty margin on the outer side instead.
    // Restyle (Meditations grid 15:6926): 338pt cards on a 393pt screen,
    // so side margin ≈ 27 = 11 peek + 16 gutter.
    private let columnPeek: CGFloat = 11
    private let columnGutter: CGFloat = 16
    private var columnSideMargin: CGFloat { columnPeek + columnGutter }
    /// Opacity for non-centered columns. Driven by .scrollTransition so
    /// the dim animates smoothly with the swipe gesture rather than
    /// snapping at the rest position. 0.2 = Figma; raise to taste if
    /// the peek feels too faint live.
    private let peekingColumnOpacity: CGFloat = 0.2

    /// Two-way binding for `.scrollPosition(id:)`. Reads/writes the same
    /// `selectedDuration` state the tab strip drives so a tap on a tab
    /// scrolls to that column and a swipe updates the active tab. The
    /// FloHaptics tick only fires for user-driven changes — programmatic
    /// writes from tab taps already produce their own selection haptic.
    private var durationScrollBinding: Binding<Int?> {
        Binding(
            get: { selectedDuration.rawValue },
            set: { newValue in
                guard let raw = newValue,
                      let duration = MeditationDuration(rawValue: raw),
                      duration != selectedDuration else { return }
                FloHaptics.selection()
                selectedDuration = duration
            }
        )
    }

    /// The themes the carousel renders. Seeded with the bundled fallback so the
    /// first frame is never empty, then replaced by the live Supabase catalog
    /// (or the disk cache offline) via `refreshCatalog()` on each Pause open.
    @State private var sessions: [MeditationSession] = MeditationCatalog.bundledFallback

    /// Favorited themes, keyed by title. Held here (not on `sessions`) so a
    /// catalog refresh can repopulate `sessions` without dropping the hearts.
    /// In-memory only, exactly as before — resets on relaunch.
    @State private var favoriteKeys: Set<String> = []

    var body: some View {
        ZStack {
            Color.white.ignoresSafeArea()

            VStack(spacing: 0) {
                // Shared header: pause icon + FLO, "Let's take a pause" title.
                ScreenHeader(
                    title: "Let's take a pause",
                    leadingIcon: "pause"
                )
                .fadeIn(delay: hasAppeared ? 0 : 0.1)

                // Duration tabs (hairline above, rule below)
                SegmentedCapsTabs(
                    options: MeditationDuration.allCases,
                    selection: $selectedDuration,
                    title: { $0.displayText },
                )
                .padding(.top, FloSpacing.lg)
                .fadeIn(delay: hasAppeared ? 0 : 0.2)

                // Three columns (5/10/60) as a peeking horizontal carousel:
                // each column snaps to a leading-aligned position with the
                // adjacent column showing ~9pt at the edge and a 24pt gutter
                // between columns. Sized with containerRelativeFrame so the
                // math follows the actual scroll-container width on any
                // device. .scrollTransition fades non-centered columns to
                // `peekingColumnOpacity` smoothly during the swipe;
                // .scrollPosition + selectedDuration keeps the tab strip
                // above in lock-step with the active column.
                //
                // Viewport bounds: the ScrollView's top edge IS the dark
                // divider above (this is the last item in the parent VStack
                // with no spacer between), and `.ignoresSafeArea(.bottom)`
                // extends its bottom edge to the screen bottom so cards
                // visibly scroll behind the tab bar. The ScrollView's own
                // frame is therefore the clip mask the design calls for —
                // no shadow ever shows above the divider, and cards can
                // pass under the nav.
                ScrollView(.horizontal) {
                    LazyHStack(spacing: columnGutter) {
                        ForEach(MeditationDuration.allCases) { duration in
                            MeditationColumn(
                                duration: duration,
                                sessions: sessions,
                                hasAppeared: hasAppeared,
                                onPlay: { session, duration in
                                    FloHaptics.medium()
                                    playerRequest = PlayerRequest(
                                        session: session,
                                        duration: duration
                                    )
                                },
                                onFavorite: { session in
                                    FloHaptics.selection()
                                    toggleFavorite(session)
                                }
                            )
                            // `width` here is already the post-contentMargins
                            // container width, so use it unchanged. The visible
                            // peek emerges naturally from the geometry:
                            //   contentMargin (33) − gutter (24) = 9pt of the
                            // adjacent column showing at each edge.
                            .containerRelativeFrame(.horizontal) { width, _ in
                                width
                            }
                            // Per-item scroll phase (-1 leading … 0 centered
                            // … +1 trailing) drives the dim. `.interactive`
                            // updates phase.value continuously during the
                            // swipe so opacity tracks the gesture rather
                            // than snapping at the rest position.
                            .scrollTransition(.interactive, axis: .horizontal) { content, phase in
                                let distance = min(1.0, abs(phase.value))
                                let opacity = 1.0 - (1.0 - peekingColumnOpacity) * distance
                                return content.opacity(opacity)
                            }
                        }
                    }
                    .scrollTargetLayout()
                }
                .contentMargins(.horizontal, columnSideMargin, for: .scrollContent)
                .scrollIndicators(.hidden)
                .scrollTargetBehavior(.viewAligned)
                .scrollPosition(id: durationScrollBinding)
                .ignoresSafeArea(.container, edges: .bottom)
            }
        }
        // The center button on this tab is a shuffle: each tap opens the
        // next meditation at the selected length (5, 10 or 60 minutes),
        // working through all of them in a mixed order before any repeats
        // (Jonathan, Nov 28).
        .onReceive(NotificationCenter.default.publisher(for: .floPauseShuffle)) { _ in
            guard let session = nextShuffledSession() else { return }
            FloHaptics.medium()
            playerRequest = PlayerRequest(session: session, duration: selectedDuration)
        }
        .fullScreenCover(item: $playerRequest) { req in
            MeditationPlayerView(
                session: req.session,
                duration: req.duration,
                onDismiss: { playerRequest = nil },
                onFavorite: { toggleFavorite(req.session) }
            )
        }
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                hasAppeared = true
            }
            // Refresh from Supabase every time Pause opens, so a catalog edit
            // shows up without a rebuild. Offline, this returns the disk cache
            // (or the bundled fallback) — Pause always has a catalog.
            Task { await refreshCatalog() }
            #if DEBUG
            // CI check (`--shuffle-twice`): shuffle, close, shuffle, close, so
            // the screenshot shows the tab bar after two shuffles.
            if ScreenshotArgs.has("--shuffle-twice"), !didRunShuffleCheck {
                didRunShuffleCheck = true
                Task { @MainActor in
                    for _ in 0..<2 {
                        try? await Task.sleep(for: .seconds(1.5))
                        NotificationCenter.default.post(name: .floPauseShuffle, object: nil)
                        try? await Task.sleep(for: .seconds(1.5))
                        playerRequest = nil
                    }
                }
            }
            #endif
        }
    }

    /// The next meditation for the shuffle button at the selected length.
    /// Every theme comes up once, in a mixed order, before any repeats, and
    /// the same one never plays twice in a row.
    private func nextShuffledSession() -> MeditationSession? {
        guard !sessions.isEmpty else { return nil }
        // Drop anything the catalog no longer has.
        var bag = (shuffleBags[selectedDuration] ?? []).filter { title in
            sessions.contains { $0.title == title }
        }
        if bag.isEmpty {
            bag = sessions.map(\.title).shuffled()
            if bag.count > 1, bag.first == lastShuffledTitle {
                bag.swapAt(0, bag.count - 1)
            }
        }
        let title = bag.removeFirst()
        shuffleBags[selectedDuration] = bag
        lastShuffledTitle = title
        return sessions.first { $0.title == title }
    }

    /// Loads the live catalog and applies it, preserving current favorites.
    private func refreshCatalog() async {
        applyCatalog(await MeditationCatalog.shared.load())
    }

    /// Replaces `sessions` with a freshly loaded catalog, re-stamping each
    /// theme's favorite state from `favoriteKeys` so hearts survive the swap.
    private func applyCatalog(_ loaded: [MeditationSession]) {
        sessions = loaded.map { session in
            var session = session
            session.isFavorite = favoriteKeys.contains(session.title)
            return session
        }
    }

    private func toggleFavorite(_ session: MeditationSession) {
        // Track by title so the state survives a catalog refresh (which rebuilds
        // the session objects, changing their ids).
        if favoriteKeys.contains(session.title) {
            favoriteKeys.remove(session.title)
        } else {
            favoriteKeys.insert(session.title)
        }
        if let index = sessions.firstIndex(where: { $0.id == session.id }) {
            withAnimation(FloAnimation.springSnappy) {
                sessions[index].isFavorite.toggle()
            }
        }
    }
}

// MARK: - Meditation Column
//
// A single duration's vertical scroll of theme cards. Extracted so the
// parent can present three columns inside a paged TabView bound to
// `selectedDuration` — tapping a duration tab and swiping the columns
// both update the same binding.
private struct MeditationColumn: View {
    let duration: MeditationDuration
    let sessions: [MeditationSession]
    let hasAppeared: Bool
    /// Column hands its own duration back so the parent's PlayerRequest
    /// captures the column-render duration, not whatever selectedDuration
    /// happens to read at tap time (which could be mid-swipe).
    let onPlay: (MeditationSession, MeditationDuration) -> Void
    let onFavorite: (MeditationSession) -> Void

    /// Bottom inset so the last card clears the custom tab bar.
    @Environment(\.tabBarClearance) private var tabBarClearance

    /// Vertical gap between stacked cards in a column (Figma spec, 28pt).
    private static let cardSpacing: CGFloat = 28
    /// Breathing room between the dark divider and the first card.
    private static let topGap: CGFloat = 21

    var body: some View {
        ScrollView {
            // Cards fill the column width edge-to-edge — no horizontal
            // padding here. The column's outer width already comes from
            // the parent's contentMargins + containerRelativeFrame.
            //
            // Top padding lives on the LazyVStack itself rather than as
            // .contentMargins(.top) on the ScrollView because the
            // horizontal parent ScrollView's content-area math doesn't
            // propagate vertical content margins down into nested
            // vertical ScrollViews — the gap silently disappeared
            // there. Padding on the stack is direct and reliable.
            //
            // Bottom padding is sized to clear the floating tab bar
            // (88pt frame + safe area + a small cushion) so the last
            // card can be scrolled fully above the nav while still
            // passing under it.
            LazyVStack(spacing: Self.cardSpacing) {
                ForEach(Array(sessions.enumerated()), id: \.element.id) { index, session in
                    MeditationCard(
                        session: session,
                        displayDuration: duration,
                        onPlay: { onPlay(session, duration) },
                        onFavorite: { onFavorite(session) }
                    )
                    .fadeIn(delay: hasAppeared ? 0 : 0.25 + Double(index) * 0.1)
                }
            }
            .padding(.top, Self.topGap)
            .padding(.bottom, tabBarClearance)
        }
        // The column is exactly card-width, so its own clip cut the cards'
        // shadow off at the sides (Brittany: "drop shadows cut off"). Let it
        // spill; the outer horizontal ScrollView's frame still clips at the
        // divider and the screen edges.
        .scrollClipDisabled()
    }
}

// MARK: - Meditation Card
//
// Width-driven card sized from the column it sits inside; height
// follows from a 338:422 (≈4:5) aspect ratio per the Summer-2026-Build
// Figma. No fixed heights anywhere — the column geometry alone decides
// how tall a card is.
//
// Layout pattern: a Color.clear base carries the aspectRatio (the only
// thing in SwiftUI with truly no intrinsic size, so .aspectRatio binds
// reliably). The image + scrim ride on `.background`, the title /
// underline / numeral overlay sits in `.overlay(alignment: .topLeading)`,
// and the centered play glyph sits in a separate `.overlay`. Wrapping
// the whole thing in `.clipShape` rounds the corners; `.shadow` paints
// FloShadow.deep underneath — the same float applied uniformly to
// every card. Active vs peeking dimming happens at the column level via
// .scrollTransition, NOT by varying the shadow.
//
// Architectural rule: the play Button and the favorite Button are
// SIBLINGS, not nested. A Button placed inside another Button's label
// breaks the outer button's tap on iOS — taps land on neither button
// reliably — so the play action never fires. Here, the card-as-Button
// sits at the base of an outer ZStack and the heart sits as a sibling
// overlay. The play Button's label contains zero interactive
// descendants. One tap anywhere on the card = onPlay; one tap on the
// heart = onFavorite, never the other way around.
struct MeditationCard: View {
    let session: MeditationSession
    let displayDuration: MeditationDuration
    let onPlay: () -> Void
    let onFavorite: () -> Void

    /// Width:height ratio for the card frame — the restyle canvas's
    /// 338 × 422 card. Card height = card width × 422/338.
    private static let aspectWidth: CGFloat = 338
    private static let aspectHeight: CGFloat = 422
    private static let cornerRadius: CGFloat = 18
    /// Play button fill: #6FA090 at 88%.
    private static let playFill = Color.floAddGreen  // matches the + (Brittany, Nov 28)

    private var displayedImageName: String {
        imageVariant(for: displayDuration, in: session)
    }

    /// Favorites live on the 60 MIN column only.
    private var showsFavorite: Bool { displayDuration == .sixty }

    var body: some View {
        ZStack(alignment: .topTrailing) {
            // BASE LAYER — single Button covering the whole card. Label
            // contains only non-interactive views.
            Button(action: onPlay) {
                Color.clear
                    .aspectRatio(Self.aspectWidth / Self.aspectHeight, contentMode: .fit)
                    .frame(maxWidth: .infinity)
                    .background(
                        ZStack {
                            Image(displayedImageName)
                                .resizable()
                                .scaledToFill()
                            LinearGradient(
                                stops: [
                                    .init(color: .black.opacity(0.45), location: 0.0),
                                    .init(color: .clear,               location: 0.35),
                                    .init(color: .clear,               location: 0.8),
                                    .init(color: .black.opacity(0.15), location: 1.0)
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        }
                    )
                    .overlay(alignment: .topLeading) {
                        VStack(alignment: .leading, spacing: 10) {
                            // Theme name bigger and tighter (Brittany, Nov 28).
                            Text(session.title)
                                .font(.floInter(20, bold: true))
                                .tracking(-0.2)
                                .foregroundColor(.white)

                            Rectangle()
                                .fill(Color.white)
                                .frame(width: 54, height: 1)

                            HStack(alignment: .firstTextBaseline, spacing: 3) {
                                Text("\(displayDuration.rawValue)")
                                    .font(.floLunary(size: 36))
                                    .foregroundColor(.white)
                                Text("mins")
                                    .font(.floLunary(size: 14))
                                    .foregroundColor(.white)
                            }
                        }
                        .shadow(color: .black.opacity(0.35), radius: 4, y: 1)
                        .padding(26)
                    }
                    .overlay(
                        FloIcon("play.fill", size: 28)
                            .foregroundStyle(.white)
                            .offset(x: 2) // optical centering of the triangle
                            .frame(width: 70, height: 70)
                            .background(Self.playFill, in: Circle())
                            .floShadow(FloShadow.control)
                            .accessibilityHidden(true)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: Self.cornerRadius, style: .continuous))
                    .floShadow(FloShadow.card)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.floPressed)
            .accessibilityLabel("Play \(session.title) meditation, \(displayDuration.rawValue) minutes")

            // SIBLING LAYER — heart sits on top, NOT inside the play Button.
            // Its tap is captured by SwiftUI's hit-testing before falling
            // through to the card button below.
            if showsFavorite {
                Button(action: onFavorite) {
                    FloIcon(session.isFavorite ? "heart.fill" : "heart", size: 23)
                        .foregroundColor(.white)
                        .scaleEffect(session.isFavorite ? 1.1 : 1.0)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.floPressed)
                .padding(10)
                .animation(FloAnimation.springBouncy, value: session.isFavorite)
                .accessibilityLabel(session.isFavorite ? "Remove from favorites" : "Add to favorites")
            }
        }
    }
}

/// Picks the duration-mapped photo variant from a session's collectible set.
/// Used by both the card list and the player so the surface stays
/// consistent with what the user tapped.
private func imageVariant(for duration: MeditationDuration, in session: MeditationSession) -> String {
    let index: Int
    switch duration {
    case .five: index = 0
    case .ten: index = 1
    case .sixty: index = 2
    }
    if session.collectibleImages.indices.contains(index) {
        return session.collectibleImages[index]
    }
    return session.imageName
}

// MARK: - Meditation Player View
//
// The session supplies the theme (background + audio source). `duration`
// drives the countdown ring, the timer label, and the natural end-of-
// session fade — the audio track itself loops indefinitely, so picking
// 60 min just keeps the same loop running for 60 min before bleeding out.
struct MeditationPlayerView: View {
    let session: MeditationSession
    let duration: MeditationDuration
    let onDismiss: () -> Void
    let onFavorite: () -> Void

    @State private var isPlaying = false
    @State private var progress: CGFloat = 0.0
    @State private var timeRemaining: Int
    @State private var timer: Timer?
    /// Wall-clock moment the session should end while playing (nil when paused).
    /// Source of truth for the countdown, so a locked/backgrounded phone still
    /// ends and fades on time regardless of timer throttling.
    @State private var endDate: Date?
    @State private var imageScale: CGFloat = 1.0
    @State private var pulseScale: CGFloat = 1.0
    @State private var pulseOpacity: Double = 0.6
    @State private var showControls = true
    @State private var audio = MeditationAudioController()
    @State private var hasStarted = false
    @State private var hasStartedAudio = false
    @Environment(\.scenePhase) private var scenePhase

    /// Fade duration applied when the session timer runs out — long enough
    /// that the loop tapers gently rather than cutting off.
    private let naturalEndFade: Double = 4.0

    init(session: MeditationSession, duration: MeditationDuration, onDismiss: @escaping () -> Void, onFavorite: @escaping () -> Void) {
        self.session = session
        self.duration = duration
        self.onDismiss = onDismiss
        self.onFavorite = onFavorite
        self._timeRemaining = State(initialValue: duration.seconds)
    }

    private let ringSize: CGFloat = 140
    private let buttonSize: CGFloat = 72

    /// Use the same `_a`/`_b`/`_c` variant the tapped card showed, so the
    /// player surface visually matches the card the user selected.
    private var displayedImageName: String {
        imageVariant(for: duration, in: session)
    }

    var body: some View {
        ZStack {
            // Full-bleed background image (ignores safe area)
            GeometryReader { geo in
                Image(displayedImageName)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .scaleEffect(imageScale)
                    .frame(width: geo.size.width, height: geo.size.height)
                    .clipped()
            }
            .ignoresSafeArea()

            // Subtle top-and-bottom dark gradient so title/timer stay
            // legible regardless of which background image is loaded.
            LinearGradient(
                colors: [
                    Color.black.opacity(0.45),
                    Color.black.opacity(0.0),
                    Color.black.opacity(0.55)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            // Content (respects safe area)
            VStack(spacing: 0) {
                topBar
                    .padding(.top, FloSpacing.sm)

                Spacer()

                centerPlayControl

                Spacer()

                // Time remaining at very bottom
                Text(formattedTime)
                    .font(.system(size: 18, weight: .black))
                    .tracking(2)
                    .foregroundColor(.white.opacity(0.9))
                    .shadow(color: .black.opacity(0.5), radius: 4, x: 0, y: 2)
                    .padding(.bottom, FloSpacing.md)
            }
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 30.0)) {
                imageScale = 1.08
            }
            if !hasStarted {
                hasStarted = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                    togglePlayPause()
                }
            }
        }
        .onDisappear {
            stopTimer()
            audio.stop()
        }
        // Mirror lock-screen / Control-Center play-pause (which drives the
        // controller directly) into the view's countdown, without calling back
        // into the controller.
        .onChange(of: audio.isPlaying) { _, controllerPlaying in
            if controllerPlaying != isPlaying {
                setPlaying(controllerPlaying, propagate: false)
            }
        }
        // Re-sync the countdown from the wall clock on return to foreground, in
        // case the per-second timer was throttled while backgrounded.
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active, isPlaying else { return }
            refreshCountdownFromClock()
        }
    }

    private var formattedTime: String {
        let mins = timeRemaining / 60
        let secs = timeRemaining % 60
        return String(format: "%d:%02d", mins, secs)
    }

    // MARK: - Top Bar
    private var topBar: some View {
        HStack {
            Button(action: {
                FloHaptics.light()
                stopTimer()
                audio.stop()
                onDismiss()
            }) {
                FloIcon("xmark", size: 18)
                    .foregroundColor(.white)
                    .frame(width: 44, height: 44)
                    .background(.ultraThinMaterial.opacity(0.6))
                    .background(Color.black.opacity(0.4))
                    .clipShape(Circle())
            }
            .buttonStyle(.floPressed)
            .accessibilityLabel("Close player")

            Spacer()

            Button(action: {
                FloHaptics.selection()
                onFavorite()
            }) {
                FloIcon(session.isFavorite ? "heart.fill" : "heart", size: 18)
                    .foregroundColor(session.isFavorite ? .phaseMenstrual : .white)
                    .frame(width: 44, height: 44)
                    .background(.ultraThinMaterial.opacity(0.6))
                    .background(Color.black.opacity(0.4))
                    .clipShape(Circle())
            }
            .buttonStyle(.floPressed)
            .animation(FloAnimation.springBouncy, value: session.isFavorite)
            .accessibilityLabel(session.isFavorite ? "Remove from favorites" : "Add to favorites")
        }
        .padding(.horizontal, FloSpacing.lg)
    }

    // MARK: - Center Play Control
    private var centerPlayControl: some View {
        ZStack {
            // Pulsating outer glow when playing
            if isPlaying {
                Circle()
                    .fill(Color.white.opacity(pulseOpacity * 0.05))
                    .frame(width: ringSize + 50, height: ringSize + 50)
                    .scaleEffect(pulseScale)
            }

            // Ring track -- translucent white
            Circle()
                .stroke(Color.white.opacity(0.2), lineWidth: 5)
                .frame(width: ringSize, height: ringSize)

            // Progress ring -- solid white arc
            Circle()
                .trim(from: 0, to: progress)
                .stroke(
                    Color.white,
                    style: StrokeStyle(lineWidth: 5, lineCap: .round)
                )
                .frame(width: ringSize, height: ringSize)
                .rotationEffect(.degrees(-90))
                .shadow(color: .white.opacity(0.4), radius: 4, x: 0, y: 0)
                .animation(.linear(duration: 1), value: progress)

            // Play/Pause button
            Button(action: togglePlayPause) {
                ZStack {
                    Circle()
                        .fill(Color.floSage)
                        .frame(width: buttonSize, height: buttonSize)
                        .shadow(color: Color.black.opacity(0.3), radius: 10, x: 0, y: 4)

                    FloIcon(isPlaying ? "pause" : "play.fill", size: 30)
                        .foregroundColor(.white)
                        .offset(x: isPlaying ? 0 : 2)
                }
            }
            .buttonStyle(.floPressed)
            .floHitTarget()
            .accessibilityLabel(isPlaying ? "Pause meditation" : "Play meditation")
        }
    }

    // MARK: - Controls
    private func togglePlayPause() {
        FloHaptics.medium()
        setPlaying(!isPlaying, propagate: true)
    }

    /// Single entry point for flipping play state. `propagate == true` drives the
    /// audio controller (in-app button); `false` is used when the change came
    /// FROM the controller (a lock-screen command), so we mirror it without a
    /// feedback loop.
    private func setPlaying(_ playing: Bool, propagate: Bool) {
        guard playing != isPlaying else { return }
        isPlaying = playing

        if playing {
            // Anchor the end to the wall clock so the countdown survives a
            // throttled timer or a spell in the background.
            endDate = Date().addingTimeInterval(TimeInterval(timeRemaining))
            startTimer()
            startPulseAnimation()
            if propagate {
                if !hasStartedAudio {
                    hasStartedAudio = true
                    audio.play(session: session, duration: duration)
                } else {
                    audio.resume()
                }
            }
        } else {
            syncRemainingFromClock()
            endDate = nil
            stopTimer()
            stopPulseAnimation()
            if propagate { audio.pause() }
        }
    }

    private func startPulseAnimation() {
        withAnimation(.easeInOut(duration: 3.0).repeatForever(autoreverses: true)) {
            pulseScale = 1.15
            pulseOpacity = 0.3
        }
    }

    private func stopPulseAnimation() {
        withAnimation(.easeOut(duration: 0.6)) {
            pulseScale = 1.0
            pulseOpacity = 0.6
        }
    }

    private func startTimer() {
        stopTimer()
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { _ in
            Task { @MainActor in refreshCountdownFromClock() }
        }
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }

    /// Recomputes `timeRemaining`/`progress` from the wall-clock `endDate` and
    /// fires the natural end when it reaches zero. Called on each tick and on
    /// return to foreground, so a locked phone still ends and fades on time.
    private func refreshCountdownFromClock() {
        syncRemainingFromClock()
        let total = duration.seconds
        progress = total > 0 ? CGFloat(total - timeRemaining) / CGFloat(total) : 0
        if timeRemaining <= 0 { finishNaturally() }
    }

    private func syncRemainingFromClock() {
        guard let endDate else { return }
        timeRemaining = max(0, Int(ceil(endDate.timeIntervalSinceNow)))
    }

    private func finishNaturally() {
        stopTimer()
        endDate = nil
        isPlaying = false
        timeRemaining = 0
        progress = 1
        stopPulseAnimation()
        FloHaptics.success()
        // Gentle fade at natural session end (vs. the snappier 1s fade on
        // explicit dismiss).
        audio.stop(fade: naturalEndFade)
    }
}

#Preview("Meditation Main") {
    MeditationMainView()
}

#Preview("Meditation Player") {
    MeditationPlayerView(
        session: MeditationSession(
            title: "MIST",
            phase: .menstrual,
            imageName: "medbg_mist_a",
            collectibleImages: ["medbg_mist_a", "medbg_mist_b", "medbg_mist_c"],
            audioFileName: "mist_05min"
        ),
        duration: .ten,
        onDismiss: {},
        onFavorite: {}
    )
}
