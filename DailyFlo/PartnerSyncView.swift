import PhotosUI
import SwiftUI

/// Profile → SYNC once a partner is connected (Brittany's "Share your light",
/// Figma 15:4422): the partner's card, then the emails they get. The person
/// sharing their cycle taps a card to choose it (light green, dark rule) or
/// leave it out (white). The partner sees the ones that are on.
struct PartnerSyncView: View {
    let relationship: PartnerRelationship
    let isTracker: Bool
    let partnerName: String

    @State private var showOptions = false
    @State private var photoItem: PhotosPickerItem?
    @State private var showPhotoPicker = false
    @State private var cardPhoto: UIImage?
    @State private var errorMessage: String?

    /// CI screenshots (`--sync-options`): skip the card so the email
    /// choices fit in one screenshot.
    private static var hideCardForScreenshot: Bool { ScreenshotArgs.has("--sync-options") }

    private var options: [PartnerEmailOption] {
        isTracker
            ? PartnerEmailOption.allCases
            : PartnerEmailOption.allCases.filter { $0.isOn(in: relationship.permissions) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: FloSpacing.lg) {
            if !Self.hideCardForScreenshot {
                partnerCard
            }

            VStack(alignment: .leading, spacing: 6) {
                Text(isTracker ? "WHAT \(partnerName.uppercased()) GETS BY EMAIL" : "WHAT YOU GET BY EMAIL")
                    .font(.floInter(12, bold: true))
                    .foregroundStyle(Color.black)
                Text(isTracker
                     ? "Tap to choose. Change these any time."
                     : "\(partnerName) chooses these.")
                    .font(.floInter(14))
                    .foregroundStyle(Color.floInk)
            }
            .padding(.top, FloSpacing.sm)

            if let errorMessage {
                Text(errorMessage)
                    .font(.floInter(14))
                    .foregroundStyle(Color.floError)
            }

            if options.isEmpty {
                Text("No emails are turned on right now.")
                    .font(.floReading(16))
                    .foregroundStyle(Color.floInk)
            }

            ForEach(options) { option in
                optionCard(option)
            }
        }
        .sheet(isPresented: $showOptions) {
            PartnerOptionsSheet(relationship: relationship, isTracker: isTracker, partnerName: partnerName)
                .presentationDetents([.medium, .large])
        }
        .photosPicker(isPresented: $showPhotoPicker, selection: $photoItem, matching: .images)
        .onChange(of: photoItem) { _, item in
            guard let item else { return }
            Task { await importPhoto(item) }
        }
        .onAppear { loadPhoto() }
    }

    // MARK: Partner card

    private var partnerCard: some View {
        VStack(spacing: 0) {
            Color.clear
                .frame(height: 208)
                .frame(maxWidth: .infinity)
                .overlay {
                    if let cardPhoto {
                        Image(uiImage: cardPhoto).resizable().scaledToFill()
                    } else {
                        Image("sunsetrocks").resizable().scaledToFill()
                    }
                }
                .clipped()
                .overlay(alignment: .bottomTrailing) { editBadge }
                .zIndex(1)

            VStack(spacing: FloSpacing.md) {
                Text(partnerName)
                    .font(.floSerif(size: 26))
                    .foregroundStyle(Color.black)
                    .padding(.top, FloSpacing.lg)

                Rectangle()
                    .fill(Color.floHairline)
                    .frame(height: 1)

                VStack(spacing: 4) {
                    Text(relationshipLabel)
                        .font(.floInter(12, bold: true))
                        .foregroundStyle(Color.black)
                    if let since = connectedSince {
                        Text(since)
                            .font(.floInter(12))
                            .foregroundStyle(Color.floInk)
                    }
                }
                .padding(.bottom, FloSpacing.lg)
            }
            .padding(.horizontal, FloSpacing.lg)
            .frame(maxWidth: .infinity)
            .background(Color.white)
        }
        .clipShape(RoundedRectangle(cornerRadius: FloRadius.lg, style: .continuous))
        .floShadow(FloShadow.designCard)
    }

    /// The pencil on the photo: change the card's photo, or manage sharing
    /// and disconnect.
    private var editBadge: some View {
        Menu {
            Button {
                showPhotoPicker = true
            } label: {
                Label("Change photo", systemImage: "photo")
            }
            Button {
                showOptions = true
            } label: {
                Label(isTracker ? "Sharing & disconnect" : "Stop supporting", systemImage: "person.crop.circle.badge.xmark")
            }
        } label: {
            ZStack {
                Circle().fill(Color.white)
                FloIcon("square.and.pencil", size: 18)
                    .foregroundStyle(Color.floDeepTeal)
            }
            .frame(width: 36, height: 36)
            .contentShape(Circle())
        }
        .padding(.trailing, FloSpacing.md)
        .offset(y: 18)
        .accessibilityLabel("Edit connection")
    }

    private var relationshipLabel: String {
        isTracker ? relationship.relationshipType.uppercased() : "SHARING WITH YOU"
    }

    private var connectedSince: String? {
        guard let date = relationship.acceptedAt else { return nil }
        let f = DateFormatter()
        f.dateFormat = "MMMM d, yyyy"
        return "Connected since \(f.string(from: date))"
    }

    // MARK: Option cards

    private func optionCard(_ option: PartnerEmailOption) -> some View {
        let isOn = option.isOn(in: relationship.permissions)
        let shape = RoundedRectangle(cornerRadius: FloRadius.lg, style: .continuous)
        return Button {
            toggle(option)
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 14) {
                    FloIcon("checkmark.circle", size: 22)
                        .foregroundStyle(isOn ? Color.floDeepTeal : Color.floButtonEdge)
                    Text(option.title)
                        .font(.floSerif(size: 22))
                        .foregroundStyle(Color.black)
                        .multilineTextAlignment(.leading)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, FloSpacing.lg)
                .padding(.top, 22)
                .padding(.bottom, 16)

                Rectangle()
                    .fill(isOn ? Color.floOptionRule : Color.floHairline)
                    .frame(height: 1)
                    .padding(.horizontal, FloSpacing.md)

                Text(isTracker ? option.detail : option.supporterDetail(trackerName: partnerName))
                    .font(.floReading(15))
                    .foregroundStyle(Color.black)
                    .lineSpacing(5)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, FloSpacing.lg + 6)
                    .padding(.top, 16)
                    .padding(.bottom, 24)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                shape
                    .fill(isOn ? Color.floOptionSelected : Color.white)
                    .floShadow(FloShadow.designCard)
            }
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .disabled(!isTracker)
        .animation(FloAnimation.springSnappy, value: isOn)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isOn ? [.isSelected] : [])
        .accessibilityHint(isTracker ? (isOn ? "Tap to stop these emails" : "Tap to send these emails") : "")
    }

    private func toggle(_ option: PartnerEmailOption) {
        guard isTracker else { return }
        FloHaptics.selection()
        errorMessage = nil
        let newValue = !option.isOn(in: relationship.permissions)
        Task {
            do {
                try await PartnerManager.shared.setPermissions([option.key: newValue], for: relationship)
            } catch {
                FloHaptics.error()
                errorMessage = (error as? PartnerError)?.errorDescription
                    ?? "Couldn't save that right now. Check your connection and try again."
            }
        }
    }

    // MARK: Card photo (kept on this phone only)

    private func loadPhoto() {
        guard JournalPhotoStore.hasPhoto(for: relationship.id) else { return }
        cardPhoto = JournalPhotoStore.image(forStoredPath: JournalPhotoStore.storedFilename(for: relationship.id))
    }

    @MainActor
    private func importPhoto(_ item: PhotosPickerItem) async {
        defer { photoItem = nil }
        guard let data = try? await item.loadTransferable(type: Data.self),
              let image = UIImage(data: data) else { return }
        JournalPhotoStore.save(image, for: relationship.id)
        withAnimation(FloAnimation.springSnappy) { cardPhoto = image }
    }
}
