import Foundation

/// What a connected partner can get emails about, chosen by the person
/// sharing their cycle on Profile → SYNC (Brittany's "Share your light"
/// design, Figma 15:4422). Each option is a `notify_*` key in
/// `partner_relationships.permissions`; `update_partner_permissions` merges
/// any key, so adding an option here needs no migration.
///
/// The choices are saved now. Nothing sends these emails yet: that needs the
/// email sender (SMTP) and a scheduled job that reads these keys.
enum PartnerEmailOption: String, CaseIterable, Identifiable {
    case menstrual = "notify_phase_menstrual"
    case follicular = "notify_phase_follicular"
    case ovulation = "notify_phase_ovulation"
    case luteal = "notify_phase_luteal"
    case periodSoon = "notify_period_soon"
    case relationshipTips = "notify_relationship_tips"

    var id: String { rawValue }
    var key: String { rawValue }

    var title: String {
        switch self {
        case .menstrual: return "Menstrual phase."
        case .follicular: return "Follicular phase."
        case .ovulation: return "Ovulation phase."
        case .luteal: return "Luteal phase."
        case .periodSoon: return "Before your period."
        case .relationshipTips: return "General relationship tips."
        }
    }

    /// Copy for the person sharing their cycle.
    var detail: String {
        switch self {
        case .menstrual, .follicular, .ovulation, .luteal:
            return "Notify this person over email that your \(phaseWord) phase has begun. They will be given helpful information about this phase."
        case .periodSoon:
            return "Notify this person over email a few days before your next period is due, so it never catches either of you off guard."
        case .relationshipTips:
            return "Send this person an occasional email with simple ideas for staying close and caring for each other through every phase."
        }
    }

    /// Copy for the partner who receives the emails.
    func supporterDetail(trackerName: String) -> String {
        switch self {
        case .menstrual, .follicular, .ovulation, .luteal:
            return "You'll get an email when \(trackerName)'s \(phaseWord) phase begins, with helpful information about it."
        case .periodSoon:
            return "You'll get an email a few days before \(trackerName)'s next period is due."
        case .relationshipTips:
            return "You'll get an occasional email with ideas for staying close through every phase."
        }
    }

    private var phaseWord: String {
        switch self {
        case .menstrual: return "Menstrual"
        case .follicular: return "Follicular"
        case .ovulation: return "Ovulation"
        case .luteal: return "Luteal"
        default: return ""
        }
    }

    /// Whether this option is on. Relationships made before these options
    /// existed carry the older `notify_on_phase_change` /
    /// `notify_on_period_start` keys, so a missing key falls back to those.
    func isOn(in permissions: [String: Bool]) -> Bool {
        if let value = permissions[key] { return value }
        switch self {
        case .menstrual:
            return permissions["notify_on_period_start"] ?? permissions["notify_on_phase_change"] ?? false
        case .follicular, .ovulation, .luteal:
            return permissions["notify_on_phase_change"] ?? false
        case .periodSoon, .relationshipTips:
            return false
        }
    }
}
