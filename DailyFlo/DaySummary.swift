import Foundation

/// The short reflection under a day's journal entries (Jonathan, Nov 28,
/// 2026): where she is in her cycle, a word on the feelings she chose, a
/// gentle acknowledgment of any symptoms, and a simple way to care for
/// herself. Written on the phone from the fixed copy below; nothing is sent
/// anywhere.
///
/// Guardrails: encouragement only. No diagnosis, no medical or clinical
/// advice, no claims about what a symptom means. When a symptom on the
/// `checkInSymptoms` list is logged, it only says it's okay to check in with
/// her doctor. All of this copy is for Brittany and Jonathan to edit.
enum DaySummary {

    static func paragraph(for entries: [JournalEntry], phase: CyclePhase) -> String {
        var sentences: [String] = [phaseLine(phase)]

        // Feelings in the order they were written, each once, at most two.
        var themes: [Theme] = []
        for entry in entries.sorted(by: { $0.date < $1.date }) {
            let theme = Theme(entry.emotion)
            if !themes.contains(theme) { themes.append(theme) }
        }
        sentences += themes.prefix(2).map(\.wisdom)

        let symptoms = orderedSymptoms(in: entries)
        if !symptoms.isEmpty {
            sentences.append("Your body carried \(listed(symptoms)) today. That is real, and it counts, so be as gentle with yourself as you would be with a friend.")
            if symptoms.contains(where: checkInSymptoms.contains) {
                sentences.append("If anything feels severe, new or worrying, it's always okay to check in with your doctor.")
            }
        }

        sentences.append(careTip(phase))
        return sentences.joined(separator: " ")
    }

    // MARK: - Phase

    private static func phaseLine(_ phase: CyclePhase) -> String {
        switch phase {
        case .menstrual:
            return "You're in your menstrual phase, when hormones are at their lowest and energy often dips."
        case .follicular:
            return "You're in your follicular phase, when energy and focus often rise as estrogen climbs."
        case .ovulation:
            return "You're in your ovulation phase, often a time of more energy and a desire to connect."
        case .luteal:
            return "You're in your luteal phase, when progesterone rises and many women feel more inward or tire more easily."
        }
    }

    private static func careTip(_ phase: CyclePhase) -> String {
        switch phase {
        case .menstrual:
            return "Give yourself permission to slow down: warmth, rest, simple meals and an earlier night are all kind choices."
        case .follicular:
            return "It's a good season to start something new or plan ahead, while still leaving room to rest."
        case .ovulation:
            return "Make time for conversation and the people you love, and step outside for fresh air if you can."
        case .luteal:
            return "Simplify where you can, protect a little quiet time, and choose nourishing food and steady sleep."
        }
    }

    // MARK: - Feelings (the founders' definitions, Nov 28, 2026)

    private enum Theme: Equatable {
        case joy, love, sorrow, fear, anger, shame, guilt, hope, gratitude

        init(_ emotion: CoreEmotion) {
            switch emotion {
            case .joy, .glad: self = .joy
            case .love: self = .love
            case .grief, .sad, .hurt, .lonely: self = .sorrow
            case .fear: self = .fear
            case .anger: self = .anger
            case .shame: self = .shame
            case .guilt: self = .guilt
            case .hope: self = .hope
            case .gratitude: self = .gratitude
            }
        }

        var wisdom: String {
            switch self {
            case .joy:
                return "Joy is a gift to receive, not something to earn. Scripture's words for it, simchah and chara, describe a gladness that can sit right alongside ordinary days, and Paul speaks of a contentment he learned (Philippians 4:11), so let yourself delight in what was good (Psalm 37:4)."
            case .love:
                return "The love you felt echoes ahavah, agape and phileo, and rachamim, a compassion tied to the word for womb. The Gospels use the same moved-in-the-gut tenderness of Jesus, so your tenderness is a strength, not a weakness."
            case .sorrow:
                return "Sorrow is not a failure of faith. Lament fills the Psalms, and Jesus himself was overwhelmed with sorrow in Gethsemane, so a heavy heart can be named and carried gently, without hurrying it."
            case .fear:
                return "Fear and worry are part of being human. The worry Jesus speaks of in Matthew 6 is merimna, a mind pulled in many directions, and Philippians 4:6 invites you to bring each worry into prayer instead of carrying it alone."
            case .anger:
                return "Anger often points to something that matters. Scripture even speaks of God's zeal, qin'ah, for what is good, so notice what your anger is protecting and let it lead to honest words rather than bitterness."
            case .shame:
                return "Shame says you are the problem; grace says you are loved. Disgrace and humiliation do not get the final word about who you are."
            case .guilt:
                return "Guilt can be a kind teacher. Paul calls it godly sorrow, the kind that leads to new life and leaves no regret (2 Corinthians 7:10), so make right what you can and then receive forgiveness."
            case .hope:
                return "Hope rests on peace: shalom, a wholeness where nothing is missing, and eirene, the peace that steadies a heart. Trust, comfort and rest are yours to lean into."
            case .gratitude:
                return "Gratitude turns the heart toward what is already good. Giving thanks doesn't deny what is hard; it widens your view to hold both."
            }
        }
    }

    // MARK: - Symptoms

    /// Logged symptoms where the reflection adds that it's okay to check in
    /// with a doctor. It never says what a symptom means.
    private static let checkInSymptoms: Set<String> = [
        "Heavy bleeding", "Shortness of breath", "Heart palpitations",
        "Raised heart rate", "High blood pressure", "Low blood pressure",
        "Fever", "Dizziness", "Migraine", "Pelvic pain", "Contractions",
    ]

    /// Each symptom once, in the order of the checklist.
    private static func orderedSymptoms(in entries: [JournalEntry]) -> [String] {
        let picked = Set(entries.flatMap { $0.symptoms ?? [] })
        let known = SymptomCatalog.all.filter(picked.contains)
        let other = picked.subtracting(SymptomCatalog.all).sorted()
        return known + other
    }

    /// "cramps", "cramps and tiredness", "cramps, bloating and headache",
    /// and "cramps, bloating, headache and more" past three.
    private static func listed(_ symptoms: [String]) -> String {
        let words = symptoms.prefix(3).map(lowercasedLabel)
        let extra = symptoms.count > 3
        switch words.count {
        case 1: return extra ? "\(words[0]) and more" : words[0]
        case 2: return extra ? "\(words[0]), \(words[1]) and more" : "\(words[0]) and \(words[1])"
        default:
            let head = words.dropLast().joined(separator: ", ")
            return extra ? "\(words.joined(separator: ", ")) and more" : "\(head) and \(words.last!)"
        }
    }

    private static func lowercasedLabel(_ label: String) -> String {
        switch label {
        case "Tired": return "tiredness"
        case "Restless": return "restlessness"
        case "Energized": return "extra energy"
        default: return label.prefix(1).lowercased() + label.dropFirst()
        }
    }
}
