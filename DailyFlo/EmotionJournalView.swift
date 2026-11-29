//
//  EmotionJournalView.swift
//  DailyFlo
//
//  Created by Jonathan Bowden on 2/2/26.
//

import SwiftUI

struct EmotionJournalView: View {
    @State private var journalManager = JournalManager.shared
    @State private var searchText: String = ""
    @State private var hasAppeared = false
    @State private var selectedEntry: JournalEntry? = nil
    @FocusState private var isSearchFocused: Bool

    private var userName: String { CycleManager.shared.userName }

    private var filteredEntries: [JournalEntry] {
        if searchText.isEmpty {
            return journalManager.entries
        }
        let query = searchText.lowercased()
        return journalManager.entries.filter {
            $0.note.lowercased().contains(query) ||
            $0.emotion.rawValue.lowercased().contains(query) ||
            $0.formattedDate.lowercased().contains(query)
        }
    }

    var body: some View {
        ZStack {
            Color.floBackground.ignoresSafeArea()

            VStack(spacing: 0) {
                // Header
                headerView
                    .fadeIn(delay: hasAppeared ? 0 : 0.1)

                // Content
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        // Greeting
                        greetingSection
                            .fadeIn(delay: hasAppeared ? 0 : 0.15)

                        // Search bar
                        searchBar
                            .padding(.top, FloSpacing.lg)
                            .fadeIn(delay: hasAppeared ? 0 : 0.2)

                        // Journal entries
                        journalEntriesList
                            .padding(.top, FloSpacing.lg)
                    }
                    .padding(.horizontal, FloSpacing.lg)
                    .padding(.bottom, 140) // Space for tab bar
                }
            }
        }
        .dismissKeyboardOnTap()
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                hasAppeared = true
            }
        }
        .fullScreenCover(item: $selectedEntry) { entry in
            JournalEntryView(entry: entry, journalManager: journalManager, onDismiss: {
                selectedEntry = nil
            })
        }
    }

    // MARK: - Header
    private var headerView: some View {
        HStack {
            // Journal/device icon
            Image("journal")
                .renderingMode(.template)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: 24, height: 24)
                .foregroundColor(.floCharcoal)
                .accessibilityLabel("Journal")

            Spacer()

            // FLO text
            Text("FLO")
                .font(.system(size: 20, weight: .black))
                .foregroundColor(.floCharcoal)
                .tracking(3)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, FloSpacing.lg)
        .padding(.vertical, FloSpacing.md)
    }

    // MARK: - Greeting Section
    private var greetingSection: some View {
        VStack(alignment: .leading, spacing: FloSpacing.xs) {
            Text("Hello, \(userName)!")
                .font(.floSerif(size: 36))
                .foregroundColor(.floCharcoal)
                .accessibilityAddTraits(.isHeader)

            Text("WAY TO TAKE TIME TO WRITE IT DOWN.")
                .font(.floLabel)
                .fontWeight(.medium)
                .foregroundColor(.floCharcoal)
                .tracking(1)
        }
        .padding(.top, FloSpacing.md)
    }

    // MARK: - Search Bar
    private var searchBar: some View {
        HStack(spacing: FloSpacing.sm) {
            FloIcon("magnifyingglass", size: 18)
                .foregroundColor(isSearchFocused ? .floSage : .floGray)
                .animation(FloAnimation.easeOutQuick, value: isSearchFocused)

            TextField("keyword search", text: $searchText)
                .font(.floSerif(size: 16))
                .foregroundColor(.floCharcoal)
                .focused($isSearchFocused)
                .submitLabel(.search)
                .accessibilityLabel("Search journal entries")

            if !searchText.isEmpty {
                Button(action: {
                    FloHaptics.light()
                    searchText = ""
                }) {
                    FloIcon("xmark.circle.fill", size: 18)
                        .foregroundColor(.floGray)
                }
                .buttonStyle(.floPressed)
                .floHitTarget()
                .transition(.opacity.combined(with: .scale))
            }
        }
        .padding(.horizontal, FloSpacing.lg)
        .padding(.vertical, FloSpacing.md)
        .background(Color.white)
        .cornerRadius(FloRadius.xl)
        // Thin outline, no shadow (Jonathan, Nov 28). The outline turns sage
        // while the field is in use.
        .overlay(
            RoundedRectangle(cornerRadius: FloRadius.xl)
                .strokeBorder(isSearchFocused ? Color.floSage : Color.floButtonEdge, lineWidth: 1)
        )
        .animation(FloAnimation.easeOutQuick, value: searchText.isEmpty)
    }

    // MARK: - Journal Entries List
    private var journalEntriesList: some View {
        LazyVStack(spacing: FloSpacing.lg) {
            let entries = filteredEntries
            if entries.isEmpty && searchText.isEmpty {
                // Empty state
                VStack(spacing: FloSpacing.md) {
                    Spacer().frame(height: FloSpacing.xxl)

                    FloIcon("book.closed", size: 55)
                        .foregroundColor(.floGray.opacity(0.4))

                    Text("No entries yet")
                        .font(.floBodyLarge)
                        .foregroundColor(.floGray)

                    Text("Tap the + button to start journaling")
                        .font(.floBodySmall)
                        .foregroundColor(.floGray.opacity(0.7))
                }
                .frame(maxWidth: .infinity)
            } else if entries.isEmpty {
                // No search results
                VStack(spacing: FloSpacing.md) {
                    Spacer().frame(height: FloSpacing.xxl)

                    FloIcon("magnifyingglass", size: 41)
                        .foregroundColor(.floGray.opacity(0.4))

                    Text("No entries match \"\(searchText)\"")
                        .font(.floBodyMedium)
                        .foregroundColor(.floGray)
                }
                .frame(maxWidth: .infinity)
            } else {
                ForEach(Array(entries.enumerated()), id: \.element.id) { index, entry in
                    JournalCardView(
                        entry: entry,
                        onTap: {
                            selectedEntry = entry
                        }
                    )
                    .fadeIn(delay: hasAppeared ? 0 : 0.25 + Double(index) * 0.1)
                }
            }
        }
    }
}

// MARK: - Journal Card View
struct JournalCardView: View {
    let entry: JournalEntry
    let onTap: () -> Void
    @State private var isPressed = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Photo banner with emotion overlay
            ZStack(alignment: .topLeading) {
                // Real photo background
                Image(entry.emotion.photoName)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(height: 140)
                    .clipped()

                // Subtle dark overlay for text legibility
                LinearGradient(
                    colors: [
                        Color.black.opacity(0.3),
                        Color.black.opacity(0.1),
                        Color.black.opacity(0.2)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 140)

                VStack(alignment: .leading, spacing: FloSpacing.xs) {
                    // Emotion chip
                    HStack(spacing: FloSpacing.xs) {
                        FloIcon(entry.emotion.icon, size: 16)
                        Text(entry.emotion.rawValue.uppercased())
                            .font(.floLabel)
                            .fontWeight(.medium)
                            .tracking(1)
                    }
                    .foregroundColor(.white)
                    .padding(.horizontal, FloSpacing.md)
                    .padding(.vertical, FloSpacing.xs)
                    .background(Color.white.opacity(0.2))
                    .cornerRadius(FloRadius.full)

                    Spacer()

                    // Intensity dots
                    HStack(spacing: 4) {
                        ForEach(1...5, id: \.self) { i in
                            Circle()
                                .fill(i <= entry.intensity ? Color.white : Color.white.opacity(0.3))
                                .frame(width: 8, height: 8)
                        }
                    }
                }
                .padding(FloSpacing.lg)
            }

            // Content section
            VStack(alignment: .leading, spacing: FloSpacing.sm) {
                FloDivider(color: Color.floGray.opacity(0.2))
                    .padding(.bottom, FloSpacing.xs)

                Text(entry.note.isEmpty ? "Untitled Entry" : entry.note)
                    .font(.floBodyMedium)
                    .fontWeight(.semibold)
                    .foregroundColor(.floCharcoal)
                    .tracking(0.5)
                    .lineLimit(2)

                VStack(alignment: .leading, spacing: 2) {
                    Text("DATE POSTED:")
                        .font(.floCaption)
                        .fontWeight(.semibold)
                        .foregroundColor(.floCharcoal)
                        .tracking(0.5)
                    Text(entry.formattedDate)
                        .font(.floBodySmall)
                        .foregroundColor(.floCharcoal)
                }
            }
            .padding(FloSpacing.lg)
        }
        .background(Color.white)
        .cornerRadius(FloRadius.lg)
        .shadow(color: FloShadow.medium.color, radius: FloShadow.medium.radius, x: 0, y: FloShadow.medium.y)
        .scaleEffect(isPressed ? 0.98 : 1.0)
        .animation(FloAnimation.buttonPress, value: isPressed)
        .onTapGesture {
            FloHaptics.light()
            onTap()
        }
        .onLongPressGesture(minimumDuration: .infinity, maximumDistance: .infinity, pressing: { pressing in
            isPressed = pressing
        }, perform: {})
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(entry.emotion.rawValue) - \(entry.note), posted on \(entry.formattedDate)")
        .accessibilityHint("Double tap to view entry")
    }
}

#Preview {
    EmotionJournalView()
}

// MARK: - Journal Feed (Option B — the v1 journal)
/// Journal tab's base view: a vertical feed with today's card on top (Add
/// entry when empty) and past days that have entries below, newest first.
/// The 2D day-card grid (Option A) was parked to v2 in June and removed
/// from the code in November 2026; it lives in git history before d3b9c96.
struct JournalFeedView: View {
    @State private var journalManager = JournalManager.shared
    @State private var detailDate: Date? = nil
    /// Non-nil while composing a new entry for a specific (empty) day card.
    @State private var newEntryDate: Date? = nil

    /// Bottom inset so the last feed card clears the custom tab bar.
    @Environment(\.tabBarClearance) private var tabBarClearance

    private let calendar = Calendar.current

    var body: some View {
        feedBody
            .fullScreenCover(item: Binding(
                get: { detailDate.map { JournalDayAnchor(date: $0) } },
                set: { detailDate = $0?.date }
            )) { anchor in
                JournalDaySheet(date: anchor.date, journalManager: journalManager) {
                    detailDate = nil
                }
            }
            .fullScreenCover(item: Binding(
                get: { newEntryDate.map { JournalDayAnchor(date: $0) } },
                set: { newEntryDate = $0?.date }
            )) { anchor in
                // Compose a new entry for the tapped day.
                JournalEntryView(
                    date: anchor.date,
                    journalManager: JournalManager.shared,
                    onDismiss: { newEntryDate = nil }
                )
            }
    }

    // MARK: - Feed
    /// Today's card on top (Add entry when empty), then past days-with-entries
    /// newest-first. Empty/future days are intentionally omitted.
    private var feedBody: some View {
        let today = calendar.startOfDay(for: Date())
        let pastEntryDays: [Date] = {
            // Group entry dates to startOfDay, drop today + future, sort desc.
            var seen = Set<Date>()
            var result: [Date] = []
            for day in journalManager.entries
                .map({ calendar.startOfDay(for: $0.date) })
                .sorted(by: >) {
                guard day < today else { continue }
                if seen.insert(day).inserted {
                    result.append(day)
                }
            }
            return result
        }()

        return ScrollView {
            LazyVStack(spacing: FloSpacing.xl) {
                feedCard(for: today)
                ForEach(pastEntryDays, id: \.self) { day in
                    feedCard(for: day)
                }
            }
            .padding(.horizontal, FloSpacing.lg)
            .padding(.top, FloSpacing.md)
            .padding(.bottom, tabBarClearance)
        }
    }

    /// Tilt of the cards behind the top card, nearest first. From Brittany's
    /// "stacked multiple entries - single day" (Figma 2529:7457): three cards
    /// of one size sharing a centre, the 2nd turned 6.66° and the 3rd 15.8°
    /// anticlockwise, each with the card shadow.
    private static let stackAngles: [Double] = [-6.66, -15.8]
    /// Room a stack takes so the 3rd card's corners stay on screen and clear
    /// of the cards above and below. This makes a stack's cards a little
    /// narrower than a single day's card.
    private static let stackSideInset: CGFloat = FloSpacing.lg
    private static let stackVerticalInset: CGFloat = 20
    /// Height of the short photo strip on cards without a photo of their own.
    private static let sliverBannerHeight: CGFloat = 72

    /// One feed row = the day-card with its chrome (white background,
    /// FloRadius.xl, soft shadow, tap-to-open). Sizes to its own content.
    /// A day with several entries shows the newest on top and the next two
    /// fanned out behind it.
    private func feedCard(for date: Date) -> some View {
        let entries = journalManager.entries(for: date).sorted { $0.date > $1.date }
        let behind = Array(entries.dropFirst().prefix(Self.stackAngles.count))
        let isStack = !behind.isEmpty
        let topIsTall = entries.first?.userPhotoURL != nil
        let shape = RoundedRectangle(cornerRadius: FloRadius.xl, style: .continuous)
        return dayCard(for: date)
            .background(Color.white)
            .clipShape(shape)
            .floShadow(FloShadow.designCard)
            .background {
                ZStack {
                    // Farthest card first, so the nearest sits on top.
                    ForEach(Array(behind.enumerated().reversed()), id: \.element.id) { index, entry in
                        stackBackCard(entry: entry, tall: topIsTall)
                            .rotationEffect(.degrees(Self.stackAngles[index]))
                    }
                }
                .accessibilityHidden(true)
            }
            .padding(.horizontal, isStack ? Self.stackSideInset : 0)
            .padding(.vertical, isStack ? Self.stackVerticalInset : 0)
            .contentShape(shape)
            .onTapGesture {
                FloHaptics.light()
                if entries.isEmpty {
                    newEntryDate = date
                } else {
                    detailDate = date
                }
            }
    }

    /// A card behind the top one, the same size as it: the entry's photo
    /// (its own, else its feeling's) over white.
    private func stackBackCard(entry: JournalEntry, tall: Bool) -> some View {
        VStack(spacing: 0) {
            Group {
                if tall {
                    Color.clear.aspectRatio(4.0 / 3.0, contentMode: .fit)
                } else {
                    Color.clear.frame(height: Self.sliverBannerHeight)
                }
            }
            .frame(maxWidth: .infinity)
            .overlay {
                if let image = userPhoto(for: entry) {
                    Image(uiImage: image)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                } else {
                    Image(entry.emotion.photoName)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                }
            }
            .clipped()
            // Lay the photo out first so it matches the top card's photo.
            .layoutPriority(1)

            Color.white
        }
        .clipShape(RoundedRectangle(cornerRadius: FloRadius.xl, style: .continuous))
        .floShadow(FloShadow.designCard)
    }

    // MARK: - Day card
    //
    // Three visual states (Brittany's Figma — Summer-2026-Build node 2029:1156):
    //   STATE 1 — no entry: short sliver banner, edit pencil top-right,
    //             muted "Add entry" title, hairline, POSTED + date.
    //   STATE 2 — entry, no user photo: short sliver banner with the entry's
    //             emotion image, edit pencil top-right, bold one-line title.
    //   STATE 3 — entry with user photo: tall 4:3 hero image on top,
    //             edit pencil bottom-right with subtle light circle
    //             backing. Gated by `entry.userPhotoURL`; the JPEG
    //             behind it lives in `JournalPhotoStore` and is loaded
    //             through `userPhoto(for:)`.
    @ViewBuilder
    private func dayCard(for date: Date) -> some View {
        let entries = journalManager.entries(for: date).sorted { $0.date > $1.date }
        if let mostRecent = entries.first {
            if mostRecent.userPhotoURL != nil {
                largePhotoCard(date: date, entry: mostRecent)
            } else {
                sliverEntryCard(date: date, entry: mostRecent)
            }
        } else {
            sliverEmptyCard(date: date)
        }
    }

    // MARK: STATE 1 — empty day
    private func sliverEmptyCard(date: Date) -> some View {
        VStack(spacing: 0) {
            sliverImageBanner(imageName: "sunsetrocks")
                .zIndex(1)
            cardContentArea(
                title: "Add entry",
                titleIsMuted: true,
                date: date
            )
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("No entries on \(longDateString(date)). Tap to add an entry.")
    }

    // MARK: STATE 2 — entry, no user photo
    private func sliverEntryCard(date: Date, entry: JournalEntry) -> some View {
        VStack(spacing: 0) {
            sliverImageBanner(imageName: entry.emotion.photoName)
                .zIndex(1)
            cardContentArea(
                title: entryTitle(entry),
                titleIsMuted: false,
                date: date
            )
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(entryTitle(entry)). Posted \(longDateString(date)). Tap to open.")
    }

    // MARK: STATE 3 — entry with user photo
    private func largePhotoCard(date: Date, entry: JournalEntry) -> some View {
        VStack(spacing: 0) {
            largeImageBanner(entry: entry)
                .zIndex(1)
            cardContentArea(
                title: entryTitle(entry),
                titleIsMuted: false,
                date: date
            )
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(entryTitle(entry)). Posted \(longDateString(date)). Tap to open.")
    }

    // MARK: - Card sub-components

    /// Short 72pt nature image. The white-circle pencil badge straddles
    /// the seam between this banner and the content area below (centered
    /// on the seam, half over the image, half over the white).
    private func sliverImageBanner(imageName: String) -> some View {
        Image(imageName)
            .resizable()
            .aspectRatio(contentMode: .fill)
            .frame(maxWidth: .infinity)
            .frame(height: Self.sliverBannerHeight)
            .clipped()
            .overlay(alignment: .bottomTrailing) {
                ZStack {
                    Circle()
                        .fill(Color.white)
                    badgeIcon(systemName: "square.and.pencil")
                }
                .frame(width: 36, height: 36)
                .padding(.trailing, FloSpacing.md)
                .offset(y: 18)
            }
    }

    /// Tall 4:3 hero for entries with an attached user photo. Renders the
    /// JPEG from `JournalPhotoStore` (loaded via `userPhoto(for:)`); if the
    /// file is missing — e.g. an entry shipped a stored URL but the bytes
    /// are gone — falls back to the emotion photo at the same shape so the
    /// card layout doesn't shift between states. Top corners are rounded
    /// by the parent card's `.clipShape` so they match `FloRadius.xl`.
    private func largeImageBanner(entry: JournalEntry) -> some View {
        Color.clear
            .aspectRatio(4.0 / 3.0, contentMode: .fit)
            .overlay {
                if let image = userPhoto(for: entry) {
                    Image(uiImage: image)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                } else {
                    Image(entry.emotion.photoName)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                }
            }
            .clipped()
            .overlay(alignment: .bottomTrailing) {
                ZStack {
                    Circle()
                        .fill(Color.white)
                    badgeIcon(systemName: "square.and.pencil")
                }
                .frame(width: 36, height: 36)
                .padding(.trailing, FloSpacing.md)
                .offset(y: 18)
            }
    }

    /// Resolves a journal entry's stored photo to an in-memory UIImage.
    /// Direct disk read per render is fine for the LazyVStack feed at
    /// current scale; revisit with a thumbnail cache if scroll feels
    /// heavy with many photo entries.
    private func userPhoto(for entry: JournalEntry) -> UIImage? {
        JournalPhotoStore.image(forStoredPath: entry.userPhotoURL)
    }

    private func badgeIcon(systemName: String) -> some View {
        FloIcon(systemName, size: 18)
            .foregroundColor(.floCharcoal)
            .allowsHitTesting(false)
    }

    /// White content block: title → hairline → POSTED + date.
    /// Title is truncated to one line at the tail. The block hugs its
    /// content vertically, ending 32pt below the date.
    private func cardContentArea(title: String, titleIsMuted: Bool, date: Date) -> some View {
        VStack(alignment: .leading, spacing: FloSpacing.md) {
            Text(title)
                .font(.system(size: 18, weight: titleIsMuted ? .regular : .bold))
                .foregroundColor(titleIsMuted ? Color.floGray.opacity(0.5) : .floCharcoal)
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(maxWidth: .infinity, alignment: .leading)

            FloDivider(color: Color.floLightGray, thickness: 0.5)

            VStack(alignment: .leading, spacing: FloSpacing.sm) {
                Text(Calendar.current.isDateInToday(date) ? "TODAY" : "POSTED")
                    .font(.floLabel)
                    .fontWeight(.semibold)
                    .foregroundColor(.floCharcoal)
                    .tracking(1.5)

                Text(postedDateString(date))
                    .font(.floBodyLarge)
                    .foregroundColor(.floCharcoal)
            }
        }
        .padding(.horizontal, FloSpacing.lg)
        // Extra 8pt nudge so the title clears the badge that straddles
        // the image/content seam.
        .padding(.top, FloSpacing.lg + FloSpacing.sm)
        .padding(.bottom, FloSpacing.xl)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background(Color.white)
    }

    /// Pull a short title out of the entry. The composer joins title + body
    /// with a newline, so the first non-empty line is the user's intended
    /// title. Falls back to the trimmed note or the emotion name.
    private func entryTitle(_ entry: JournalEntry) -> String {
        let trimmedWhole = entry.note.trimmingCharacters(in: .whitespacesAndNewlines)
        if let firstNewline = trimmedWhole.firstIndex(of: "\n") {
            let candidate = String(trimmedWhole[..<firstNewline])
                .trimmingCharacters(in: .whitespaces)
            if !candidate.isEmpty { return candidate }
        }
        return trimmedWhole.isEmpty ? entry.emotion.rawValue : trimmedWhole
    }

    // MARK: - Date formatting

    private func longDateString(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "EEEE, MMMM d, yyyy"
        return f.string(from: date)
    }

    /// "May 28, 2026" — used under the POSTED label on day-cards.
    private func postedDateString(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "MMMM d, yyyy"
        return f.string(from: date)
    }
}

/// Identifiable wrapper so a Date can drive a `.sheet(item:)`.
private struct JournalDayAnchor: Identifiable {
    let date: Date
    var id: Date { date }
}

// MARK: - Journal Day Sheet
/// A day's entries, stacked oldest to newest with their time marks (Brittany's
/// sketch), and ADD ANOTHER ENTRY at the bottom. Opened from a calendar date
/// that already has entries and from the journal feed's day cards.
struct JournalDaySheet: View {
    let date: Date
    let journalManager: JournalManager
    let onDismiss: () -> Void

    @State private var selectedEntry: JournalEntry? = nil
    @State private var composing = false

    private var entries: [JournalEntry] {
        journalManager.entries(for: date).sorted { $0.date < $1.date }
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            FloHairline()

            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    if entries.isEmpty {
                        Text("Nothing logged on this day yet.")
                            .font(.floReading(16))
                            .foregroundStyle(Color.floInk)
                            .padding(.horizontal, 30)
                            .padding(.vertical, 28)
                    } else {
                        ForEach(entries) { entry in
                            Button {
                                FloHaptics.light()
                                selectedEntry = entry
                            } label: {
                                entryRow(entry)
                            }
                            .buttonStyle(.plain)
                            FloRuleLine()
                        }

                        daySummary
                    }
                }
            }
            .scrollIndicators(.hidden)
            // CI screenshots (`--day-bottom`): open at the end to show the reflection.
            .defaultScrollAnchor(ScreenshotArgs.has("--day-bottom") ? .bottom : .top)

            FloHairline()

            OutlinedActionButton(
                title: entries.isEmpty ? "Add entry" : "Add another entry",
                icon: "plus"
            ) {
                composing = true
            }
            .padding(.horizontal, 36)
            .padding(.top, 12)
            .padding(.bottom, FloSpacing.md)
        }
        .background(Color.floBackground.ignoresSafeArea())
        .fullScreenCover(item: $selectedEntry) { entry in
            JournalEntryView(entry: entry, journalManager: journalManager, onDismiss: {
                selectedEntry = nil
            })
        }
        .fullScreenCover(isPresented: $composing) {
            JournalEntryView(date: date, journalManager: journalManager, onDismiss: {
                composing = false
            })
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: FloSpacing.xs) {
            FloBackButton(action: onDismiss)

            VStack(alignment: .leading, spacing: 6) {
                Text("DATE:")
                    .font(.floInter(12, bold: true))
                    .foregroundStyle(Color.black)
                Text(longDay)
                    .font(.floInter(16))
                    .foregroundStyle(Color.black)
                Text(CycleManager.shared.phase(for: date).name)
                    .font(.floInter(13))
                    .foregroundStyle(Color.floInk)
            }

            Spacer()

            Text(entries.count == 1 ? "1 ENTRY" : "\(entries.count) ENTRIES")
                .font(.floInter(11, bold: true))
                .foregroundStyle(Color.floInk)
        }
        .padding(.leading, FloSpacing.sm)
        .padding(.trailing, FloSpacing.lg)
        .padding(.vertical, 12)
    }

    /// Photo preview on top (the entry's own photo, else its feeling's photo,
    /// as on the entry screen), then time mark, feeling, symptoms and the
    /// start of the text. The founders looked at photo-left and photo-right
    /// rows on Nov 28, 2026 and kept this one.
    private func entryRow(_ entry: JournalEntry) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            photoPreview(entry)

            HStack(alignment: .top, spacing: FloSpacing.md) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(entry.formattedTime)
                        .font(.floInter(12, bold: true))
                        .foregroundStyle(Color.black)

                    Text(entry.emotion.rawValue)
                        .font(.floSerif(size: 26))
                        .foregroundStyle(Color.black)

                    if let symptoms = entry.symptoms, !symptoms.isEmpty {
                        Text(symptoms.joined(separator: "  ·  "))
                            .font(.floInter(13))
                            .foregroundStyle(Color.floInk)
                    }

                    if !entry.note.isEmpty {
                        Text(entry.note)
                            .font(.floReading(16))
                            .foregroundStyle(Color.black)
                            .lineLimit(3)
                            .lineSpacing(4)
                            .padding(.top, 2)
                    }
                }

                Spacer(minLength: 0)

                FloIcon("chevron.right", size: 16)
                    .foregroundStyle(Color.floInk)
                    .padding(.top, 2)
            }
        }
        .padding(.horizontal, 30)
        .padding(.vertical, 20)
        .contentShape(Rectangle())
    }

    private func photoPreview(_ entry: JournalEntry) -> some View {
        // scaledToFill overflows its frame; pin it to a fixed band and clip.
        Color.clear
            .frame(height: 150)
            .frame(maxWidth: .infinity)
            .overlay {
                if let image = JournalPhotoStore.image(forStoredPath: entry.userPhotoURL) {
                    Image(uiImage: image).resizable().scaledToFill()
                } else {
                    Image(entry.emotion.photoName).resizable().scaledToFill()
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            .accessibilityHidden(true)
    }

    /// A short reflection on the day, under its entries (see `DaySummary`).
    private var daySummary: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("YOUR DAY")
                .font(.floInter(12, bold: true))
                .foregroundStyle(Color.black)

            Text(DaySummary.paragraph(for: entries, phase: CycleManager.shared.phase(for: date)))
                .font(.floReading(16))
                .foregroundStyle(Color.black)
                .lineSpacing(6)
                .fixedSize(horizontal: false, vertical: true)

            Text("Gentle encouragement, not medical advice.")
                .font(.floInter(11))
                .foregroundStyle(Color.floInk)
        }
        .padding(FloSpacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.floOptionSelected, in: RoundedRectangle(cornerRadius: FloRadius.lg, style: .continuous))
        .padding(.horizontal, 30)
        .padding(.vertical, 24)
    }

    private var longDay: String {
        let f = DateFormatter()
        f.dateFormat = "MMMM d, yyyy"
        return f.string(from: date)
    }
}

// MARK: - Journal Base View (header + feed or filtered list)
/// Journal tab's base view. Persistent header with greeting + search at top.
/// Below the header: the day-card feed when search is empty, or a filtered
/// list of entries when the user is searching.
struct JournalBaseView: View {
    @State private var journalManager = JournalManager.shared
    @State private var searchText: String = ""
    @State private var selectedEntry: JournalEntry? = nil
    @State private var hasAppeared = false
    @FocusState private var isSearchFocused: Bool

    /// Bottom inset so the last entry clears the custom tab bar.
    @Environment(\.tabBarClearance) private var tabBarClearance

    private var userName: String { CycleManager.shared.userName }

    private var filteredEntries: [JournalEntry] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !query.isEmpty else { return journalManager.entries }
        return journalManager.entries.filter {
            $0.note.lowercased().contains(query) ||
            $0.emotion.rawValue.lowercased().contains(query) ||
            $0.formattedDate.lowercased().contains(query)
        }
    }

    var body: some View {
        ZStack {
            Color.floBackground.ignoresSafeArea()

            VStack(spacing: 0) {
                // Shared header: journal icon + FLO, "Hello, name!", eyebrow.
                ScreenHeader(
                    title: "Hello, \(userName)!",
                    eyebrow: "Way to take time to write it down.",
                    leadingIcon: "journal"
                )

                searchBar
                    .padding(.horizontal, Layout.screenMargin)
                    .padding(.top, FloSpacing.lg)
                    .padding(.bottom, FloSpacing.md)

                if searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    JournalFeedView()
                } else {
                    searchResultsList
                }
            }
        }
        // No whole-screen tap-to-dismiss here: it competed with the search
        // field's own tap, so the field often wouldn't take focus. Scrolling
        // and the Search key dismiss the keyboard instead.
        .scrollDismissesKeyboard(.immediately)
        .fullScreenCover(item: $selectedEntry) { entry in
            JournalEntryView(entry: entry, journalManager: journalManager, onDismiss: {
                selectedEntry = nil
            })
        }
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                hasAppeared = true
            }
        }
    }

    private var searchBar: some View {
        HStack(spacing: FloSpacing.sm) {
            FloIcon("magnifyingglass", size: 18)
                .foregroundColor(isSearchFocused ? .floSage : .floGray)
                .animation(FloAnimation.easeOutQuick, value: isSearchFocused)

            TextField("keyword search", text: $searchText)
                .font(.floSerif(size: 16))
                .foregroundColor(.floCharcoal)
                .focused($isSearchFocused)
                .submitLabel(.search)
                .accessibilityLabel("Search journal entries")

            if !searchText.isEmpty {
                Button(action: {
                    FloHaptics.light()
                    searchText = ""
                }) {
                    FloIcon("xmark.circle.fill", size: 18)
                        .foregroundColor(.floGray)
                }
                .buttonStyle(.floPressed)
                .floHitTarget()
                .transition(.opacity.combined(with: .scale))
            }
        }
        .padding(.horizontal, FloSpacing.lg)
        .padding(.vertical, FloSpacing.md)
        .background(Color.white)
        .cornerRadius(FloRadius.xl)
        // Thin outline, no shadow (Jonathan, Nov 28). The outline turns sage
        // while the field is in use.
        .overlay(
            RoundedRectangle(cornerRadius: FloRadius.xl)
                .strokeBorder(isSearchFocused ? Color.floSage : Color.floButtonEdge, lineWidth: 1)
        )
        .animation(FloAnimation.easeOutQuick, value: searchText.isEmpty)
    }

    // MARK: - Search results list
    private var searchResultsList: some View {
        ScrollView {
            LazyVStack(spacing: FloSpacing.lg) {
                let entries = filteredEntries
                if entries.isEmpty {
                    VStack(spacing: FloSpacing.md) {
                        Spacer().frame(height: FloSpacing.xxl)

                        FloIcon("magnifyingglass", size: 41)
                            .foregroundColor(.floGray.opacity(0.4))

                        Text("No entries match \"\(searchText)\"")
                            .font(.floBodyMedium)
                            .foregroundColor(.floGray)
                    }
                    .frame(maxWidth: .infinity)
                } else {
                    ForEach(entries) { entry in
                        JournalCardView(
                            entry: entry,
                            onTap: { selectedEntry = entry }
                        )
                    }
                }
            }
            .padding(.horizontal, FloSpacing.lg)
            .padding(.top, FloSpacing.md)
            .padding(.bottom, tabBarClearance)
        }
    }
}

#Preview("Journal Feed") {
    JournalFeedView()
}

#Preview("Journal Tab (header + feed)") {
    JournalBaseView()
}
