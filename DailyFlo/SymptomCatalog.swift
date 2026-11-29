import Foundation

/// The symptoms a journal entry can check off. Brittany and Jonathan own this
/// list: edit the labels here (they are stored as plain text on each entry,
/// in `emotion_entries.symptoms`, so renaming one later leaves old entries
/// showing the old label).
///
/// Added Nov 28, 2026 at the founders' request, which replaces the May 26
/// "never ask for symptoms" rule. "Heavy bleeding" is a plain checkbox the
/// founders asked for; there is still no light / medium / heavy flow selector.
enum SymptomCatalog {
    struct Section: Identifiable {
        let title: String
        let symptoms: [String]
        var id: String { title }
    }

    static let sections: [Section] = [
        Section(title: "Head & body", symptoms: [
            "Headache",
            "Migraine",
            "Dizziness",
            "Back ache",
            "Joint pain",
            "Muscle aches",
            "Swelling",
        ]),
        Section(title: "Cycle & pelvic", symptoms: [
            "Cramps",
            "Spotting",
            "Heavy bleeding",
            "Contractions",
            "Pelvic pain",
            "Tender breasts",
            "Vaginal dryness",
            "Vaginal discharge",
            "Frequent urination",
        ]),
        Section(title: "Skin & hair", symptoms: [
            "Acne",
            "Dry skin",
            "Rash",
            "Hair loss",
        ]),
        Section(title: "Digestion & weight", symptoms: [
            "Bloating",
            "Nausea",
            "Cravings",
            "Appetite change",
            "Heartburn",
            "Loose bowels",
            "Constipation",
            "Weight gain",
            "Weight loss",
        ]),
        Section(title: "Heart & breathing", symptoms: [
            "Heart palpitations",
            "Raised heart rate",
            "High blood pressure",
            "Low blood pressure",
            "Shortness of breath",
        ]),
        Section(title: "Temperature", symptoms: [
            "Hot flashes",
            "Night sweats",
            "Chills",
            "Fever",
            "Elevated basal temp",
        ]),
        Section(title: "Sleep & energy", symptoms: [
            "Tired",
            "Lack of sleep",
            "Trouble sleeping",
            "Restless legs",
            "Restless",
            "Brain fog",
            "Energized",
        ]),
        Section(title: "Cold & allergy", symptoms: [
            "Cough",
            "Runny nose",
            "Watery eyes",
            "Sneezing",
            "Sore throat",
            "Congestion",
        ]),
    ]

    static var all: [String] { sections.flatMap(\.symptoms) }
}
