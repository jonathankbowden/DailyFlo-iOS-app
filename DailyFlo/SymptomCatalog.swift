import Foundation

/// The symptoms a journal entry can check off. Brittany and Jonathan own this
/// list: edit the labels here (they are stored as plain text on each entry,
/// in `emotion_entries.symptoms`, so renaming one later leaves old entries
/// showing the old label).
///
/// Added Nov 28, 2026 at the founders' request, which replaces the May 26
/// "never ask for symptoms" rule. Still no flow / heaviness.
enum SymptomCatalog {
    struct Section: Identifiable {
        let title: String
        let symptoms: [String]
        var id: String { title }
    }

    static let sections: [Section] = [
        Section(title: "Body", symptoms: [
            "Cramps",
            "Headache",
            "Bloating",
            "Tender breasts",
            "Back ache",
            "Acne",
            "Nausea",
            "Spotting",
            "Hot flashes",
            "Elevated basal temp",
        ]),
        Section(title: "Energy & rest", symptoms: [
            "Tired",
            "Trouble sleeping",
            "Cravings",
            "Restless",
            "Energized",
        ]),
    ]

    static var all: [String] { sections.flatMap(\.symptoms) }
}
