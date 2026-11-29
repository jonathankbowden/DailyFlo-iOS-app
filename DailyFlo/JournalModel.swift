//
//  JournalModel.swift
//  DailyFlo
//
//  Created by Jonathan Bowden on 2/2/26.
//

import SwiftUI

// MARK: - Feelings
/// The feeling a journal entry carries.
///
/// `selectable` is the founders' list of nine (Nov 28, 2026) and the only set
/// the entry screen offers. The four legacy cases come from the earlier
/// eight-feeling list; they are kept so entries saved with them still open
/// and show the word they were saved with. Nothing new can pick them.
enum CoreEmotion: String, CaseIterable, Codable {
    case joy = "Joy"
    case love = "Love"
    case grief = "Grief"
    case fear = "Fear"
    case anger = "Anger"
    case shame = "Shame"
    case hope = "Hope"
    case gratitude = "Gratitude"
    case guilt = "Guilt"

    // Legacy (not offered any more).
    case glad = "Glad"
    case sad = "Sad"
    case hurt = "Hurt"
    case lonely = "Lonely"

    /// The feelings offered on the entry screen, in the founders' order.
    static let selectable: [CoreEmotion] = [
        .joy, .love, .grief, .fear, .anger, .shame, .hope, .gratitude, .guilt,
    ]

    var isLegacy: Bool { !Self.selectable.contains(self) }

    /// Reads the current words and the four that were renamed on Nov 28, 2026
    /// (Angry, Afraid, Ashamed, Guilty), so the local cache and any writes
    /// still waiting in the offline queue keep decoding after the update.
    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(String.self)
        if let value = CoreEmotion(rawValue: raw) {
            self = value
            return
        }
        switch raw {
        case "Angry": self = .anger
        case "Afraid": self = .fear
        case "Ashamed": self = .shame
        case "Guilty": self = .guilt
        default:
            throw DecodingError.dataCorruptedError(
                in: container, debugDescription: "Unknown feeling '\(raw)'"
            )
        }
    }

    var color: Color {
        switch self {
        case .joy, .love, .hope, .gratitude, .glad: return .emotionGlad
        case .grief, .sad: return .emotionSad
        case .anger: return .emotionAngry
        case .fear, .shame, .guilt, .hurt, .lonely: return .emotionFear
        }
    }

    var icon: String {
        switch self {
        case .joy, .glad: return "sun.max.fill"
        case .love: return "heart"
        case .grief, .sad: return "cloud.rain.fill"
        case .fear: return "exclamationmark.triangle.fill"
        case .anger: return "flame.fill"
        case .shame: return "eye.slash.fill"
        case .hope: return "sunrise"
        case .gratitude: return "gift"
        case .guilt: return "hand.raised.fill"
        case .hurt: return "heart.slash.fill"
        case .lonely: return "person.fill.questionmark"
        }
    }

    /// Nature photo shown for each feeling (entry header, feed cards, the
    /// day's list) when the entry has no photo of its own.
    var photoName: String {
        switch self {
        case .joy, .glad: return "sunsetrocks"
        case .love: return "wave"
        case .grief, .sad: return "cloudystars"
        case .fear: return "nightsky"
        case .anger: return "wavecrash"
        case .shame: return "caves"
        case .hope: return "mtnpath"
        case .gratitude: return "treetops"
        case .guilt: return "mtns"
        case .hurt: return "rocks"
        case .lonely: return "starynight"
        }
    }

    /// The value stored in `emotion_entries.primary_emotion` (checked by a
    /// CHECK constraint; see the Nov 28, 2026 migration). Display strings stay
    /// in `rawValue`.
    var databaseValue: String { rawValue.lowercased() }

    init?(databaseValue: String) {
        guard let match = Self.allCases.first(where: { $0.databaseValue == databaseValue }) else {
            return nil
        }
        self = match
    }
}

// MARK: - Journal Entry
struct JournalEntry: Identifiable, Codable {
    let id: UUID
    let date: Date
    let emotion: CoreEmotion
    let intensity: Int // 1-5 scale
    let note: String
    let cyclePhase: Int // Raw value of CyclePhase

    // Optional user-uploaded photo for the entry. Stored as a
    // `JournalPhotoStore`-relative filename (e.g. "<uuid>.jpg") whose
    // bytes live at Documents/JournalImages/. Persisted through the
    // local UserDefaults cache (via CodingKeys) so the feed shows the
    // image immediately after save and after a relaunch. The Supabase
    // row mapper still drops it because `emotion_entries` has no
    // photo_url column — cloud sync of user photos is a future step.
    var userPhotoURL: String? = nil

    /// Symptoms checked for this entry (labels from `SymptomCatalog`). Optional
    /// so caches written before symptoms existed still decode.
    var symptoms: [String]? = nil

    init(id: UUID = UUID(), date: Date = Date(), emotion: CoreEmotion, intensity: Int, note: String, cyclePhase: CyclePhase, userPhotoURL: String? = nil, symptoms: [String]? = nil) {
        self.id = id
        self.date = date
        self.emotion = emotion
        self.intensity = intensity
        self.note = note
        self.cyclePhase = cyclePhase.rawValue
        self.userPhotoURL = userPhotoURL
        self.symptoms = symptoms
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case date
        case emotion
        case intensity
        case note
        case cyclePhase
        case userPhotoURL
        case symptoms
    }

    var phase: CyclePhase {
        CyclePhase(rawValue: cyclePhase) ?? .menstrual
    }

    /// A copy with the given fields changed; identity and date are kept so
    /// `JournalManager.updateEntry` updates the same row.
    func updating(emotion: CoreEmotion? = nil, note: String? = nil, userPhotoURL: String?? = nil) -> JournalEntry {
        JournalEntry(
            id: id,
            date: date,
            emotion: emotion ?? self.emotion,
            intensity: intensity,
            note: note ?? self.note,
            cyclePhase: phase,
            userPhotoURL: userPhotoURL ?? self.userPhotoURL,
            symptoms: symptoms
        )
    }

    var formattedDate: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "EEEE, MMMM d"
        return formatter.string(from: date)
    }

    var formattedTime: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "h:mm a"
        return formatter.string(from: date)
    }
}

// MARK: - Sample Data
// DEBUG only — demo fixtures for SwiftUI previews. Never compiled into a
// Release build, and never seeded into a real user's journal (a fresh install
// starts empty; see JournalManager.loadFromCache).
#if DEBUG
extension JournalEntry {
    static let sampleEntries: [JournalEntry] = [
        JournalEntry(
            date: Date().addingTimeInterval(-86400 * 0),
            emotion: .joy,
            intensity: 4,
            note: "Feeling grateful for the sunshine today. Had a lovely morning walk and the fresh air really lifted my spirits.",
            cyclePhase: .ovulation
        ),
        JournalEntry(
            date: Date().addingTimeInterval(-86400 * 1),
            emotion: .grief,
            intensity: 3,
            note: "Missing my family. Called mom which helped a lot. Sometimes you just need to hear a familiar voice.",
            cyclePhase: .ovulation
        ),
        JournalEntry(
            date: Date().addingTimeInterval(-86400 * 2),
            emotion: .anger,
            intensity: 2,
            note: "Frustrated with work deadlines but managed to stay calm. Deep breaths really do help.",
            cyclePhase: .follicular
        ),
        JournalEntry(
            date: Date().addingTimeInterval(-86400 * 3),
            emotion: .joy,
            intensity: 5,
            note: "Amazing yoga class this morning. My body feels strong and my mind is clear. Love this phase of my cycle!",
            cyclePhase: .follicular
        ),
        JournalEntry(
            date: Date().addingTimeInterval(-86400 * 5),
            emotion: .fear,
            intensity: 3,
            note: "Anxious about the presentation next week. Writing down my fears helps put them in perspective.",
            cyclePhase: .menstrual
        ),
        JournalEntry(
            date: Date().addingTimeInterval(-86400 * 6),
            emotion: .hope,
            intensity: 2,
            note: "Quiet evening at home. Journaling and tea are my companions tonight. It's okay to need alone time.",
            cyclePhase: .menstrual
        ),
        JournalEntry(
            date: Date().addingTimeInterval(-86400 * 8),
            emotion: .gratitude,
            intensity: 3,
            note: "A comment from a friend stung today. Trying to give myself grace and remember it wasn't intentional.",
            cyclePhase: .luteal
        ),
        JournalEntry(
            date: Date().addingTimeInterval(-86400 * 10),
            emotion: .joy,
            intensity: 4,
            note: "Cooked a new recipe for dinner and it turned out beautifully. Small wins matter.",
            cyclePhase: .luteal
        )
    ]
}
#endif
