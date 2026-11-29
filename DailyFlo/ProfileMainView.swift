//
//  ProfileMainView.swift
//  DailyFlo
//
//  Created by Jonathan Bowden on 2/3/26.
//

import StoreKit
import Supabase
import SwiftUI

// MARK: - Profile Main View
struct ProfileMainView: View {
    @State private var selectedTab: ProfileTab = ScreenshotArgs.has("--settings") ? .settings
        : ScreenshotArgs.has("--sync") ? .sync : .cycle
    @State private var hasAppeared = false
    @State private var showConnect = false
    /// The connected partner (if any) decides what SYNC shows.
    @State private var partnerManager = PartnerManager.shared
    @State private var showAccountSettings = false
    @State private var showSignOutConfirm = false
    #if DEBUG
    @State private var showResetConfirm = false
    #endif
    @State private var showComingSoon = false
    #if DEBUG
    @State private var showSubscriptionDebug = false
    #endif
    @State private var isSigningOut = false
    #if DEBUG
    @State private var isResetting = false
    #endif
    @State private var signOutErrorMessage: String?

    // Account deletion (App Store Guideline 5.1.1(v)).
    @State private var showDeleteConfirm = false
    @State private var isDeleting = false
    @State private var deleteErrorMessage: String?
    private let subs = SubscriptionManager.shared

    // Restore Purchases (reachable from Settings, independent of the paywall).
    @State private var isRestoring = false
    @State private var restoreMessage: String?
    @State private var restoreToastType: FloToastStyle.ToastType = .info

    @State private var profile: UserProfileRow?
    @State private var profileEmail: String?
    @State private var isLoadingProfile = false
    @State private var profileLoadFailed = false

    private let cycleManager = CycleManager.shared

    /// Bottom inset so the last row clears the custom tab bar, injected by
    /// `ContentView` (bar height + device safe-area inset).
    @Environment(\.tabBarClearance) private var tabBarClearance

    /// The user's chosen name, or "" when we don't have one yet. We NEVER
    /// derive a name from the email address — an email local-part (e.g. an
    /// Apple private-relay prefix like "7hcwmfhmfb") is not a name. Callers
    /// render a neutral greeting when this is empty; onboarding fills it in.
    private var displayName: String {
        if let name = profile?.displayName, !name.isEmpty { return name }
        let cached = cycleManager.userName
        if !cached.isEmpty && cached != "Friend" { return cached }
        return ""
    }

    /// "Hello, Name!" when we have a name, otherwise a neutral greeting.
    private var greetingTitle: String {
        displayName.isEmpty ? "Hello!" : "Hello, \(displayName)!"
    }

    /// Avatar monogram, or "" (no name yet) so the caller shows a person glyph.
    private var avatarInitial: String {
        displayName.isEmpty ? "" : String(displayName.prefix(1)).uppercased()
    }

    private var userName: String { displayName }
    private var currentPhase: String { cycleManager.currentPhaseLabel }
    private var nextPeriodDate: String { cycleManager.nextPeriodFormatted }

    enum ProfileTab: String, CaseIterable {
        case cycle = "CYCLE"
        case sync = "SYNC"
        case settings = "SETTINGS"
    }

    var body: some View {
        ZStack {
            Color.white.ignoresSafeArea()

            VStack(spacing: 0) {
                ScreenHeader(
                    title: greetingTitle,
                    eyebrow: currentPhase,
                    subtitle: "Next period: \(nextPeriodDate)",
                    leadingIcon: "partner"
                )
                .fadeIn(delay: hasAppeared ? 0 : 0.1)

                Rectangle()
                    .fill(Color(hex: "E5E5E5"))
                    .frame(height: 1)
                    .padding(.top, FloSpacing.lg)

                tabSelector
                    .fadeIn(delay: hasAppeared ? 0 : 0.2)

                Rectangle()
                    .fill(Color(hex: "707070"))
                    .frame(height: 1)

                ScrollView {
                    VStack(spacing: 0) {
                        tabContent
                    }
                    .padding(.bottom, tabBarClearance)
                }
                .background(Color(hex: "F8F8F8"))
            }
        }
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                hasAppeared = true
            }
        }
        .task { await partnerManager.refresh() }
        // The center button on this tab (add a partner) opens SYNC.
        .onReceive(NotificationCenter.default.publisher(for: .floProfileShowSync)) { _ in
            withAnimation(FloAnimation.springSnappy) { selectedTab = .sync }
        }
        .task {
            await loadProfile()
        }
        .alert("Coming Soon", isPresented: $showComingSoon) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("This feature will be available in a future update.")
        }
        .alert("Sign out of DailyFLO?", isPresented: $showSignOutConfirm) {
            Button("Sign Out", role: .destructive) { performSignOut() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("You'll need to sign in again to access your cycle and journal.")
        }
        .alert("Delete your account?", isPresented: $showDeleteConfirm) {
            Button("Delete", role: .destructive) { performDeleteAccount() }
            if subs.isPro {
                Button("Manage Subscription") { Task { await openManageSubscriptions() } }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(deleteAlertMessage)
        }
        #if DEBUG
        .alert("Reset DailyFLO?", isPresented: $showResetConfirm) {
            Button("Reset", role: .destructive) { performReset() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("You'll be signed out, all local data will be wiped, and you'll go through onboarding again. Your cloud account is preserved — sign in to restore your data.")
        }
        #endif
        .overlay(alignment: .bottom) {
            if let message = signOutErrorMessage {
                Text(message)
                    .floToast(.error)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .padding(.bottom, FloSpacing.xxl)
                    .animation(FloAnimation.springGentle, value: signOutErrorMessage)
            }
        }
        .overlay(alignment: .bottom) {
            if let message = restoreMessage {
                Text(message)
                    .floToast(restoreToastType)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .padding(.bottom, FloSpacing.xxl)
                    .animation(FloAnimation.springGentle, value: restoreMessage)
            }
        }
        .overlay(alignment: .bottom) {
            if let message = deleteErrorMessage {
                Text(message)
                    .floToast(.error)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .padding(.bottom, FloSpacing.xxl)
                    .animation(FloAnimation.springGentle, value: deleteErrorMessage)
            }
        }
        #if DEBUG
        .sheet(isPresented: $showSubscriptionDebug) {
            SubscriptionDebugView(onClose: { showSubscriptionDebug = false })
        }
        #endif
    }

    @ViewBuilder
    private var tabContent: some View {
        switch selectedTab {
        case .cycle:
            cycleTabContent
        case .sync:
            syncTabContent
        case .settings:
            settingsTabContent
        }
    }

    // MARK: - Profile loading
    private func loadProfile() async {
        let auth = SupabaseClient.shared.auth
        guard let user = auth.currentSession?.user else {
            profileLoadFailed = true
            return
        }

        await MainActor.run {
            profileEmail = user.email
            isLoadingProfile = true
            profileLoadFailed = false
        }

        do {
            let row: UserProfileRow = try await SupabaseClient.shared
                .from("profiles")
                .select("display_name, life_stage, timezone, temperature_unit")
                .eq("user_id", value: user.id)
                .single()
                .execute()
                .value

            await MainActor.run {
                profile = row
                isLoadingProfile = false
            }
        } catch {
            // Profile row may not exist yet (e.g., trigger hasn't run) — fall back
            // gracefully to email-derived display and don't block the UI.
            await MainActor.run {
                profileLoadFailed = true
                isLoadingProfile = false
            }
        }
    }

    // MARK: - Reset (wipe local data + sign out) — DEBUG only, never ships in Release.
    #if DEBUG
    private func performReset() {
        guard !isResetting else { return }
        FloHaptics.medium()
        isResetting = true

        // Wipe the entire app's UserDefaults domain. This clears everything we
        // store locally (onboarding flags, cycle cache, journal cache, etc) in
        // one shot. Supabase Auth uses Keychain, not UserDefaults, so the
        // separate signOut() below is what actually invalidates the session.
        if let bundleID = Bundle.main.bundleIdentifier {
            UserDefaults.standard.removePersistentDomain(forName: bundleID)
        }

        Task { @MainActor in
            defer { isResetting = false }
            do {
                try await SupabaseClient.shared.auth.signOut()
                // App-level auth observer routes to onboarding because
                // hasCompletedOnboarding was just wiped.
            } catch {
                FloHaptics.error()
                signOutErrorMessage = "Reset finished locally, but sign-out failed. \(error.localizedDescription)"
                DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                    withAnimation { signOutErrorMessage = nil }
                }
            }
        }
    }
    #endif

    // MARK: - Sign Out
    private func performSignOut() {
        guard !isSigningOut else { return }
        FloHaptics.medium()
        isSigningOut = true

        Task { @MainActor in
            defer { isSigningOut = false }
            do {
                try await SupabaseClient.shared.auth.signOut()
                // App-level auth listener will transition to .signIn
            } catch {
                FloHaptics.error()
                signOutErrorMessage = "Couldn't sign out. \(error.localizedDescription)"
                DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                    withAnimation { signOutErrorMessage = nil }
                }
            }
        }
    }

    // MARK: - Delete Account

    /// Base copy plus Apple's required subscription notice when the user is Pro.
    private var deleteAlertMessage: String {
        var message = "This permanently deletes your cycles, journal and partner connections. It can't be undone."
        if subs.isPro {
            message += "\n\nDeleting your account doesn't cancel your App Store subscription — manage or cancel it in the App Store."
        }
        return message
    }

    private func performDeleteAccount() {
        guard !isDeleting else { return }
        FloHaptics.medium()
        isDeleting = true

        Task { @MainActor in
            defer { isDeleting = false }
            do {
                try await AccountDeletion.deleteAccount()
                // On success the Supabase session ends and the app-level auth
                // listener routes to onboarding — nothing more to do here.
            } catch {
                FloHaptics.error()
                deleteErrorMessage = "Couldn't delete your account. \(error.localizedDescription)"
                DispatchQueue.main.asyncAfter(deadline: .now() + 4) {
                    withAnimation { deleteErrorMessage = nil }
                }
            }
        }
    }

    /// Opens the system "Manage Subscriptions" sheet so the user can cancel an
    /// App Store subscription that account deletion won't touch.
    private func openManageSubscriptions() async {
        guard let scene = UIApplication.shared.connectedScenes
            .first(where: { $0.activationState == .foregroundActive }) as? UIWindowScene else { return }
        do {
            try await AppStore.showManageSubscriptions(in: scene)
        } catch {
            #if DEBUG
            print("ProfileMainView: showManageSubscriptions failed: \(error)")
            #endif
        }
    }

    // MARK: - Tab Selector
    private var tabSelector: some View {
        let allTabs = ProfileTab.allCases
        return HStack(spacing: 0) {
            ForEach(Array(allTabs.enumerated()), id: \.element) { index, tab in
                Button(action: {
                    FloHaptics.selection()
                    withAnimation(FloAnimation.springSnappy) {
                        selectedTab = tab
                    }
                }) {
                    Text(tab.rawValue)
                        .font(.floLabel)
                        .fontWeight(.medium)
                        .foregroundColor(.floCharcoal)
                        .tracking(1)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, FloSpacing.sm)
                        .background(selectedTab == tab ? Color.floMint.opacity(0.5) : Color.clear)
                        .cornerRadius(FloRadius.sm)
                }
                .buttonStyle(PlainButtonStyle())
                .accessibilityLabel(tab.rawValue)
                .accessibilityAddTraits(selectedTab == tab ? [.isSelected] : [])

                // Divider between tabs - hide when adjacent tab is selected
                if index < allTabs.count - 1 {
                    let nextTab = allTabs[index + 1]
                    if selectedTab != tab && selectedTab != nextTab {
                        Rectangle()
                            .fill(Color.floGray.opacity(0.3))
                            .frame(width: 1, height: 20)
                    }
                }
            }
        }
        .padding(.horizontal, FloSpacing.lg)
        .padding(.vertical, FloSpacing.sm)
    }

    // MARK: - Cycle Tab Content
    private var cycleTabContent: some View {
        let cl = cycleManager.cycleLength
        let pl = cycleManager.periodLength
        let ovDays = 3
        let follDays = max(1, cl - 14 - 2 - pl)
        let lutDays = max(1, cl - (pl + follDays + ovDays))

        return VStack(spacing: FloSpacing.md) {
            let stats: [(String, String, String)] = [
                ("01", "CYCLE", "tracked so far."),
                (String(format: "%02d", cl), "DAYS", "in your cycle."),
                (String(format: "%02d", follDays), "DAYS", "avg Follicular phase."),
                (String(format: "%02d", ovDays), "DAYS", "avg Ovulation phase."),
                (String(format: "%02d", lutDays), "DAYS", "avg Luteal phase."),
                (String(format: "%02d", pl), "DAYS", "avg Menstrual phase.")
            ]
            ForEach(Array(stats.enumerated()), id: \.offset) { index, data in
                cycleStatCard(value: data.0, unit: data.1, description: data.2)
                    .fadeIn(delay: hasAppeared ? 0 : 0.25 + Double(index) * 0.05)
            }
        }
        .padding(.horizontal, FloSpacing.lg)
        .padding(.top, FloSpacing.lg)
    }

    private func cycleStatCard(value: String, unit: String, description: String) -> some View {
        HStack(spacing: FloSpacing.md) {
            // Value and unit
            HStack(alignment: .firstTextBaseline, spacing: FloSpacing.xs) {
                Text(value)
                    .font(.floSerif(size: 36))
                    .foregroundColor(.floCharcoal)

                Text(unit)
                    .font(.floCaption)
                    .fontWeight(.semibold)
                    .foregroundColor(.floCharcoal)
                    .tracking(1)
            }
            .frame(width: 120, alignment: .leading)

            // Description in serif font
            Text(description)
                .font(.floSerif(size: 18))
                .foregroundColor(.floCharcoal)

            Spacer()
        }
        .padding(.horizontal, FloSpacing.lg)
        .padding(.vertical, FloSpacing.lg)
        .background(Color.white)
        .cornerRadius(FloRadius.lg)
    }

    // MARK: - Sync Tab Content
    /// Who is looking at SYNC: the signed-in user (the demo tracker in Debug
    /// screenshot runs).
    private var syncViewerId: UUID? {
        #if DEBUG
        if PartnerManager.isDemoPartner { return PartnerManager.demoTrackerId }
        #endif
        return SupabaseClient.shared.auth.currentSession?.user.id
    }

    /// Connected: the partner's card and the email choices. Otherwise the
    /// invite card.
    @ViewBuilder
    private var syncTabContent: some View {
        if let relationship = partnerManager.activeRelationship {
            let name = relationship.partnerDisplayName(viewedBy: syncViewerId)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            PartnerSyncView(
                relationship: relationship,
                isTracker: relationship.isTracker(syncViewerId),
                partnerName: name.isEmpty ? "Your partner" : name
            )
            .padding(.horizontal, FloSpacing.lg)
            .padding(.top, FloSpacing.lg)
            .fadeIn(delay: hasAppeared ? 0 : 0.2)
        } else {
            notConnectedSyncContent
        }
    }

    private var notConnectedSyncContent: some View {
        VStack(spacing: FloSpacing.lg) {
            // Connect CTA
            VStack(spacing: FloSpacing.md) {
                ZStack {
                    Circle()
                        .fill(Color.floSage.opacity(0.1))
                        .frame(width: 100, height: 100)

                    FloIcon("person.2.circle", size: 51)
                        .foregroundColor(.floSage)
                }

                Text("Share Your Cycle")
                    .font(.floDisplaySmall)
                    .foregroundColor(.floCharcoal)

                Text("Help your partner understand your cycle and support you through each phase.")
                    .font(.floBodyMedium)
                    .foregroundColor(.floGray)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, FloSpacing.lg)

                Button(action: {
                    FloHaptics.medium()
                    showConnect = true
                }) {
                    HStack(spacing: FloSpacing.sm) {
                        FloIcon("paperplane.fill", size: 23)
                        Text("Connect a Partner")
                    }
                    .font(.floButton)
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, FloSpacing.md)
                    .background(Color.floSage)
                    .cornerRadius(FloRadius.full)
                }
                .padding(.horizontal, FloSpacing.lg)
            }
            .padding(.vertical, FloSpacing.xl)
            .fadeIn(delay: hasAppeared ? 0 : 0.25)

            // Phase notification card
            PhaseNotificationCard(
                phaseName: cycleManager.currentPhase.name.replacingOccurrences(of: " Phase", with: ""),
                description: "Notify your partner over email when your \(cycleManager.currentPhase.name.replacingOccurrences(of: " Phase", with: "")) phase begins. They will be given helpful information about this phase."
            )
            .padding(.horizontal, FloSpacing.lg)
            .fadeIn(delay: hasAppeared ? 0 : 0.3)
        }
        .padding(.top, FloSpacing.lg)
        .fullScreenCover(isPresented: $showConnect, onDismiss: {
            Task { await partnerManager.refresh() }
        }) {
            ConnectMainView()
        }
    }

    // MARK: - Settings Tab Content
    private var settingsTabContent: some View {
        VStack(spacing: FloSpacing.md) {
            // Account info card
            VStack(alignment: .leading, spacing: FloSpacing.sm) {
                HStack(spacing: FloSpacing.md) {
                    ZStack {
                        Circle()
                            .fill(Color.floSage.opacity(0.2))
                            .frame(width: 48, height: 48)

                        if isLoadingProfile && profile == nil {
                            FloLoadingIndicator(size: 20, color: .floSage, lineWidth: 2)
                        } else if avatarInitial.isEmpty {
                            FloIcon("person.fill", size: 25)
                                .foregroundColor(.floSage)
                        } else {
                            Text(avatarInitial)
                                .font(.floDisplaySmall)
                                .foregroundColor(.floSage)
                        }
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text(displayName.isEmpty ? "Welcome" : displayName)
                            .font(.floBodyLarge)
                            .fontWeight(.medium)
                            .foregroundColor(.floCharcoal)

                        if let email = profileEmail, !email.isEmpty {
                            Text(email)
                                .font(.floBodySmall)
                                .foregroundColor(.floGray)
                                .lineLimit(1)
                                .truncationMode(.middle)
                        } else {
                            Text("Day \(cycleManager.currentDayOfCycle) of \(cycleManager.cycleLength)")
                                .font(.floBodySmall)
                                .foregroundColor(.floGray)
                        }
                    }

                    Spacer()
                }
            }
            .padding(FloSpacing.lg)
            .background(Color.white)
            .cornerRadius(FloRadius.lg)
            .shadow(color: FloShadow.small.color, radius: FloShadow.small.radius, x: 0, y: FloShadow.small.y)
            .fadeIn(delay: hasAppeared ? 0 : 0.25)

            // Settings rows (Brittany, Nov 28: Cycle Settings, Notifications
            // and Restore Purchases removed; Restore stays on the paywall).
            let settingsItems: [(String, String)] = [
                ("Privacy", "lock.circle"),
                ("Help & Support", "questionmark.circle"),
                ("About DailyFLO", "info.circle")
            ]
            ForEach(Array(settingsItems.enumerated()), id: \.offset) { index, data in
                if data.0 == "Privacy" {
                    settingsRow(title: data.0, icon: data.1) {
                        if let url = URL(string: "https://dailyflo.app/privacy") {
                            UIApplication.shared.open(url)
                        }
                    }
                    .fadeIn(delay: hasAppeared ? 0 : 0.3 + Double(index) * 0.05)
                } else {
                    settingsRow(title: data.0, icon: data.1)
                        .fadeIn(delay: hasAppeared ? 0 : 0.3 + Double(index) * 0.05)
                }
            }

            // Manage plan
            settingsSectionLabel("MANAGE PLAN")
            settingsRow(title: "Deactivate account", icon: "person.crop.circle.badge.xmark") {
                Task { await openManageSubscriptions() }
            }

            #if DEBUG
            developerRow
                .fadeIn(delay: hasAppeared ? 0 : 0.3 + Double(settingsItems.count + 1) * 0.05)
            #endif

            // My account
            settingsSectionLabel("MY ACCOUNT")

            // Sign out
            Button(action: {
                FloHaptics.light()
                showSignOutConfirm = true
            }) {
                HStack(spacing: FloSpacing.sm) {
                    if isSigningOut {
                        FloLoadingIndicator(size: 18, color: .floCharcoal, lineWidth: 2)
                    } else {
                        FloIcon("rectangle.portrait.and.arrow.right", size: 21)
                    }

                    Text("Sign Out")
                        .font(.floButton)
                }
                .foregroundColor(.floCharcoal)
                .frame(maxWidth: .infinity)
                .padding(.vertical, FloSpacing.md)
                .background(Color.white)
                .cornerRadius(FloRadius.lg)
                .overlay(
                    RoundedRectangle(cornerRadius: FloRadius.lg)
                        .stroke(Color.floButtonEdge, lineWidth: 1)
                )
            }
            .buttonStyle(.floPressed)
            .disabled(isSigningOut)
            .fadeIn(delay: hasAppeared ? 0 : 0.5)
            .accessibilityLabel("Sign out")
            .accessibilityHint("Sign out of your DailyFLO account")

            // Delete Account — permanent, App Store Guideline 5.1.1(v).
            Button(action: {
                FloHaptics.light()
                showDeleteConfirm = true
            }) {
                HStack(spacing: FloSpacing.sm) {
                    if isDeleting {
                        FloLoadingIndicator(size: 18, color: .floCharcoal, lineWidth: 2)
                    } else {
                        FloIcon("trash", size: 21)
                    }

                    Text(isDeleting ? "Deleting…" : "Delete Account")
                        .font(.floButton)
                }
                .foregroundColor(.floCharcoal)
                .frame(maxWidth: .infinity)
                .padding(.vertical, FloSpacing.md)
                .background(Color.white)
                .cornerRadius(FloRadius.lg)
                .overlay(
                    RoundedRectangle(cornerRadius: FloRadius.lg)
                        .stroke(Color.floButtonEdge, lineWidth: 1)
                )
            }
            .buttonStyle(.floPressed)
            .disabled(isDeleting || isSigningOut)
            .fadeIn(delay: hasAppeared ? 0 : 0.55)
            .accessibilityLabel("Delete account")
            .accessibilityHint("Permanently deletes your account and all your data")

            // Reset app & onboarding — DEBUG only, never ships in Release.
            #if DEBUG
            Button(action: {
                FloHaptics.light()
                showResetConfirm = true
            }) {
                HStack {
                    if isResetting {
                        FloLoadingIndicator(size: 18, color: .floGray, lineWidth: 2)
                    } else {
                        FloIcon("arrow.counterclockwise.circle", size: 23)
                            .foregroundColor(.floGray)
                    }

                    Text("Reset App & Onboarding")
                        .font(.floBodyMedium)
                        .foregroundColor(.floGray)

                    Spacer()

                    Text("Demo")
                        .font(.floCaption)
                        .foregroundColor(.floGray.opacity(0.6))
                        .padding(.horizontal, FloSpacing.sm)
                        .padding(.vertical, FloSpacing.xxs)
                        .background(Color.floGray.opacity(0.1))
                        .cornerRadius(FloRadius.full)
                }
                .padding(.horizontal, FloSpacing.lg)
                .padding(.vertical, FloSpacing.md)
                .background(Color.white)
                .cornerRadius(FloRadius.lg)
            }
            .buttonStyle(.floPressed)
            .disabled(isResetting)
            .fadeIn(delay: hasAppeared ? 0 : 0.55)
            .accessibilityLabel("Reset app and onboarding")
            .accessibilityHint("Signs you out and wipes local data so you can start over")
            #endif

            // Version info
            Text("DailyFlo v1.0")
                .font(.floCaption)
                .foregroundColor(.floGray.opacity(0.5))
                .padding(.top, FloSpacing.md)
                .fadeIn(delay: hasAppeared ? 0 : 0.6)
        }
        .padding(.horizontal, FloSpacing.lg)
        .padding(.top, FloSpacing.lg)
    }

    private func settingsSectionLabel(_ text: String) -> some View {
        Text(text)
            .font(.floInter(12, bold: true))
            .foregroundColor(.black)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, FloSpacing.md)
    }

    private func settingsRow(title: String, icon: String, action: (() -> Void)? = nil) -> some View {
        Button(action: {
            FloHaptics.light()
            if let action { action() } else { showComingSoon = true }
        }) {
            HStack {
                FloIcon(icon, size: 23)
                    .foregroundColor(.floCharcoal)

                // DM Serif on the settings page (Brittany, Nov 28).
                Text(title)
                    .font(.floSerif(size: 18))
                    .foregroundColor(.floCharcoal)

                Spacer()

                FloIcon("chevron.right", size: 16)
                    .foregroundColor(.floGray)
            }
            .padding(.horizontal, FloSpacing.lg)
            .padding(.vertical, FloSpacing.md)
            .background(Color.white)
            .cornerRadius(FloRadius.lg)
        }
        .buttonStyle(.floPressed)
        .accessibilityLabel(title)
    }

    // MARK: - Restore Purchases
    //
    // App Store requires a restore affordance outside the paywall. Runs the
    // same RevenueCat restore the paywall uses and reports the result inline
    // with a toast — no sheet, no navigation.
    private var restorePurchasesRow: some View {
        Button(action: { Task { await performRestore() } }) {
            HStack {
                if isRestoring {
                    FloLoadingIndicator(size: 20, color: .floCharcoal, lineWidth: 2)
                } else {
                    FloIcon("arrow.clockwise.circle", size: 23)
                        .foregroundColor(.floCharcoal)
                }

                Text("Restore Purchases")
                    .font(.floBodyMedium)
                    .foregroundColor(.floCharcoal)

                Spacer()
            }
            .padding(.horizontal, FloSpacing.lg)
            .padding(.vertical, FloSpacing.md)
            .background(Color.white)
            .cornerRadius(FloRadius.lg)
        }
        .buttonStyle(.floPressed)
        .disabled(isRestoring)
        .accessibilityLabel("Restore purchases")
        .accessibilityHint("Restores a previous DailyFLO Pro purchase on this Apple ID")
    }

    private func performRestore() async {
        guard !isRestoring else { return }
        FloHaptics.light()
        isRestoring = true
        defer { isRestoring = false }

        do {
            switch try await SubscriptionManager.shared.restorePurchases() {
            case .restored:
                FloHaptics.success()
                showRestoreToast("DailyFLO Pro restored.", type: .success)
            case .nothingToRestore:
                showRestoreToast("No active DailyFLO Pro subscription found on this Apple ID.", type: .info)
            }
        } catch {
            FloHaptics.error()
            showRestoreToast("Couldn't restore purchases. \(error.localizedDescription)", type: .error)
        }
    }

    private func showRestoreToast(_ message: String, type: FloToastStyle.ToastType) {
        restoreToastType = type
        withAnimation(FloAnimation.springGentle) { restoreMessage = message }
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
            withAnimation { restoreMessage = nil }
        }
    }

    #if DEBUG
    private var developerRow: some View {
        Button(action: {
            FloHaptics.light()
            showSubscriptionDebug = true
        }) {
            HStack {
                FloIcon("hammer.circle", size: 23)
                    .foregroundColor(.floCharcoal)

                Text("Developer")
                    .font(.floBodyMedium)
                    .foregroundColor(.floCharcoal)

                Spacer()

                Text("DEBUG")
                    .font(.floCaption)
                    .foregroundColor(.floGray.opacity(0.7))
                    .padding(.horizontal, FloSpacing.sm)
                    .padding(.vertical, FloSpacing.xxs)
                    .background(Color.floGray.opacity(0.1))
                    .cornerRadius(FloRadius.full)

                FloIcon("chevron.right", size: 16)
                    .foregroundColor(.floGray)
            }
            .padding(.horizontal, FloSpacing.lg)
            .padding(.vertical, FloSpacing.md)
            .background(Color.white)
            .cornerRadius(FloRadius.lg)
        }
        .buttonStyle(.floPressed)
        .accessibilityLabel("Developer")
        .accessibilityHint("Opens the subscription debug inspector")
    }
    #endif
}

// MARK: - Profile row (maps the columns this view reads from `profiles`)
struct UserProfileRow: Decodable, Equatable {
    let displayName: String
    let lifeStage: String?
    let timezone: String?
    let temperatureUnit: String?

    enum CodingKeys: String, CodingKey {
        case displayName = "display_name"
        case lifeStage = "life_stage"
        case timezone
        case temperatureUnit = "temperature_unit"
    }
}

// MARK: - Partner Card
struct PartnerCard: View {
    let name: String
    let email: String
    let isConnected: Bool

    // Placeholder gradient for partner photo
    private var photoGradient: LinearGradient {
        LinearGradient(
            colors: [
                Color(hex: "5B7B7A"),
                Color(hex: "3A8B8B"),
                Color(hex: "2E6B5E")
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    var body: some View {
        VStack(spacing: 0) {
            // Photo section
            ZStack(alignment: .bottomTrailing) {
                photoGradient
                    .frame(width: 280, height: 220)

                // Edit button
                Button(action: {
                    FloHaptics.light()
                }) {
                    FloIcon("square.and.pencil", size: 18)
                        .foregroundColor(.floGray)
                        .padding(FloSpacing.sm)
                        .background(Color.white.opacity(0.95))
                        .clipShape(Circle())
                        .shadow(color: .black.opacity(0.1), radius: 4, x: 0, y: 2)
                }
                .buttonStyle(.floPressed)
                .padding(FloSpacing.md)
                .accessibilityLabel("Edit partner photo")
            }

            // Info section
            VStack(spacing: FloSpacing.sm) {
                // Name in serif font
                Text(name)
                    .font(.floSerif(size: 24))
                    .foregroundColor(.floCharcoal)

                // Divider
                FloDivider()
                    .padding(.horizontal, FloSpacing.xl)

                // Partner label and email
                VStack(spacing: 2) {
                    Text("PARTNER")
                        .font(.floCaption)
                        .fontWeight(.semibold)
                        .foregroundColor(.floCharcoal)
                        .tracking(1)

                    Text(email)
                        .font(.floBodySmall)
                        .foregroundColor(.floCharcoal)
                }
            }
            .padding(.vertical, FloSpacing.lg)
            .frame(width: 280)
            .background(Color.white)
        }
        .cornerRadius(FloRadius.lg)
        .shadow(color: FloShadow.medium.color, radius: FloShadow.medium.radius, x: 0, y: FloShadow.medium.y)
    }
}

// MARK: - Add Partner Card
struct AddPartnerCard: View {
    var body: some View {
        Button(action: {
            FloHaptics.light()
        }) {
            VStack {
                Spacer()

                FloIcon("plus.circle", size: 46)
                    .foregroundColor(.floGray.opacity(0.5))

                Text("Add Partner")
                    .font(.floBodyMedium)
                    .foregroundColor(.floGray)

                Spacer()
            }
            .frame(width: 150, height: 320)
            .background(Color.white)
            .cornerRadius(FloRadius.lg)
            .shadow(color: FloShadow.small.color, radius: FloShadow.small.radius, x: 0, y: FloShadow.small.y)
        }
        .buttonStyle(.floPressed)
        .accessibilityLabel("Add a partner")
    }
}

// MARK: - Phase Notification Card
struct PhaseNotificationCard: View {
    let phaseName: String
    let description: String
    @State private var isEnabled: Bool = true

    var body: some View {
        VStack(alignment: .leading, spacing: FloSpacing.md) {
            // Header with checkbox
            HStack(spacing: FloSpacing.sm) {
                Button(action: {
                    FloHaptics.selection()
                    withAnimation(FloAnimation.springSnappy) {
                        isEnabled.toggle()
                    }
                }) {
                    FloIcon(isEnabled ? "checkmark.circle.fill" : "circle", size: 23)
                        .foregroundColor(isEnabled ? .floTeal : .floGray)
                }
                .buttonStyle(PlainButtonStyle())
                .accessibilityLabel(isEnabled ? "Notification enabled" : "Notification disabled")

                // Phase name in serif font
                Text("\(phaseName) phase.")
                    .font(.floSerif(size: 20))
                    .foregroundColor(.floCharcoal)
            }

            // Divider
            FloDivider()

            // Description
            Text(description)
                .font(.floBodySmall)
                .foregroundColor(.floCharcoal)
                .lineSpacing(4)
        }
        .padding(FloSpacing.lg)
        .background(Color.white)
        .cornerRadius(FloRadius.lg)
        .shadow(color: FloShadow.small.color, radius: FloShadow.small.radius, x: 0, y: FloShadow.small.y)
    }
}

#Preview {
    ProfileMainView()
}
