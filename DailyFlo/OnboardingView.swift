//
//  OnboardingView.swift
//  DailyFlo
//
//  Created by Jonathan Bowden on 2/3/26.
//

import SwiftUI

// MARK: - Onboarding Data Model
struct OnboardingPage: Identifiable {
    let id: Int
    let title: String
    let subtitle: String
    let imageName: String?
    let inputType: OnboardingInputType
}

enum OnboardingInputType {
    case none
    case textField(placeholder: String, keyboardType: UIKeyboardType)
    case datePicker
    /// Cycle length and period length on one screen.
    case cycleRhythm
    case singleSelect(options: [String])
}

/// Page ids, in order. The id doubles as the page index (TabView tag and
/// progress-dot position), so they must stay 0-based and contiguous.
enum OnboardingPageID {
    static let welcome = 0
    static let name = 1
    static let birthDate = 2
    static let lastPeriod = 3
    static let cycleRhythm = 4
}

// MARK: - Main Onboarding View
//
// Restyled Nov 28, 2026 to match the rest of the app: white page, the shared
// back arrow and FLO wordmark, a thin progress line, a left-aligned serif
// title with an Inter subtitle and hairline, quiet inputs, and one outlined
// CONTINUE button. Pages change with a button only (no swipe), so the 13+
// gate and the name check can't be skipped.
struct OnboardingView: View {
    @Binding var isOnboardingComplete: Bool
    @State private var currentPage = OnboardingView.screenshotPage
    @State private var userName = ""
    @State private var birthDate: Date = Calendar.current.date(byAdding: .year, value: -18, to: Date()) ?? Date()
    @State private var lastPeriodDate = Date()
    @State private var cycleLength = 28
    @State private var periodLength = 5
    @State private var isTransitioning = false
    @State private var showValidationError = false
    /// Which way the last page change went, for the slide direction.
    @State private var goingForward = true

    /// CI screenshots (`--onboarding-page=N`) open on page N. Always 0 in
    /// Release.
    private static var screenshotPage: Int {
        #if DEBUG
        for arg in ProcessInfo.processInfo.arguments where arg.hasPrefix("--onboarding-page=") {
            return Int(arg.dropFirst("--onboarding-page=".count)) ?? 0
        }
        #endif
        return 0
    }

    private let pages: [OnboardingPage] = [
        OnboardingPage(
            id: OnboardingPageID.welcome,
            title: "Welcome.",
            subtitle: "A daily rhythm for mind, body and soul, shaped around your cycle.",
            imageName: nil,
            inputType: .none
        ),
        OnboardingPage(
            id: OnboardingPageID.name,
            title: "What should\nwe call you?",
            subtitle: "Just a first name is perfect.",
            imageName: nil,
            inputType: .textField(placeholder: "Your name", keyboardType: .default)
        ),
        OnboardingPage(
            id: OnboardingPageID.birthDate,
            title: "When were\nyou born?",
            subtitle: "DailyFLO is for ages 13 and up.",
            imageName: nil,
            inputType: .datePicker
        ),
        OnboardingPage(
            id: OnboardingPageID.lastPeriod,
            title: "When did your\nlast period start?",
            subtitle: "Your best guess is fine. You can change it later.",
            imageName: nil,
            inputType: .datePicker
        ),
        OnboardingPage(
            id: OnboardingPageID.cycleRhythm,
            title: "Your cycle\nrhythm.",
            subtitle: "How long your cycle usually runs, first day to first day, and how long your period lasts.",
            imageName: nil,
            inputType: .cycleRhythm
        )
    ]

    /// Age in whole years, used for the 13+ gate on page 2.
    private var ageInYears: Int {
        let comps = Calendar.current.dateComponents([.year], from: birthDate, to: Date())
        return comps.year ?? 0
    }

    private var isWelcome: Bool { currentPage == OnboardingPageID.welcome }
    private var isLast: Bool { currentPage == pages.count - 1 }

    var body: some View {
        VStack(spacing: 0) {
            topBar

            ZStack {
                OnboardingPageView(
                    page: pages[currentPage],
                    userName: $userName,
                    birthDate: $birthDate,
                    lastPeriodDate: $lastPeriodDate,
                    cycleLength: $cycleLength,
                    periodLength: $periodLength,
                    showValidationError: $showValidationError
                )
                .id(currentPage)
                .transition(.asymmetric(
                    insertion: .move(edge: goingForward ? .trailing : .leading).combined(with: .opacity),
                    removal: .move(edge: goingForward ? .leading : .trailing).combined(with: .opacity)
                ))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .clipped()

            FloHairline()

            continueButton
                .padding(.horizontal, 30)
                .padding(.top, 14)
                .padding(.bottom, FloSpacing.lg)
        }
        .background(Color.white.ignoresSafeArea())
        .dismissKeyboardOnTap()
    }

    // MARK: - Top bar: back arrow, step, FLO, progress line

    private var topBar: some View {
        VStack(spacing: 0) {
            HStack(spacing: FloSpacing.xs) {
                if isWelcome {
                    Color.clear.frame(width: 44, height: 44)
                } else {
                    FloBackButton(action: goBack)
                }

                Spacer()

                if !isWelcome {
                    Text("STEP \(currentPage) OF \(pages.count - 1)")
                        .font(.floInter(11, bold: true))
                        .tracking(0.8)
                        .foregroundStyle(Color.floInk)
                        .accessibilityLabel("Step \(currentPage) of \(pages.count - 1)")
                }

                Spacer()

                Text("FLO")
                    .font(.floInter(16, bold: true))
                    .foregroundStyle(Color.black)
                    .frame(width: 44, alignment: .trailing)
                    .accessibilityHidden(true)
            }
            .padding(.leading, FloSpacing.sm)
            .padding(.trailing, 30)
            .padding(.top, 6)
            .padding(.bottom, 10)

            // Thin progress line: grey track, deep-teal fill.
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Rectangle().fill(Color.floHairline)
                    Rectangle()
                        .fill(Color.floDeepTeal)
                        .frame(width: geo.size.width * progress)
                }
            }
            .frame(height: 2)
            .opacity(isWelcome ? 0 : 1)
            .animation(FloAnimation.springGentle, value: currentPage)
            .accessibilityHidden(true)
        }
    }

    private var progress: CGFloat {
        CGFloat(currentPage) / CGFloat(max(1, pages.count - 1))
    }

    // MARK: - Continue

    private var continueButton: some View {
        OutlinedActionButton(
            title: isWelcome ? "Get started" : (isLast ? "Finish" : "Continue"),
            icon: "arrow.right"
        ) {
            goNext()
        }
        .opacity(canProceed ? 1 : 0.5)
        .disabled(isTransitioning)
        .accessibilityLabel(isLast ? "Finish setup" : "Continue")
    }

    // MARK: - Validation
    private var canProceed: Bool {
        switch pages[currentPage].inputType {
        case .textField:
            return !userName.trimmingCharacters(in: .whitespaces).isEmpty
        case .datePicker:
            // Birth-date page enforces the 13+ gate. Last-period page is unrestricted.
            if currentPage == OnboardingPageID.birthDate {
                return ageInYears >= 13
            }
            return true
        default:
            return true
        }
    }

    // MARK: - Navigation Actions
    private func goBack() {
        guard currentPage > 0, !isTransitioning else { return }
        FloHaptics.light()
        isTransitioning = true
        goingForward = false
        withAnimation(FloAnimation.springGentle) {
            currentPage -= 1
        }
        showValidationError = false
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            isTransitioning = false
        }
    }

    private func goNext() {
        guard !isTransitioning else { return }

        if !canProceed {
            showValidationError = true
            FloHaptics.warning()
            return
        }

        FloHaptics.light()
        isTransitioning = true
        showValidationError = false

        if currentPage < pages.count - 1 {
            goingForward = true
            withAnimation(FloAnimation.springGentle) {
                currentPage += 1
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                isTransitioning = false
            }
        } else {
            completeOnboarding()
        }
    }

    private func completeOnboarding() {
        FloHaptics.success()

        // Save user preferences to UserDefaults. These also serve as the local
        // cache for CycleManager / ProfileMainView. The pending flag tells
        // CycleManager's auth observer to upsert this payload to Supabase the
        // moment the user actually signs in.
        UserDefaults.standard.set(userName.trimmingCharacters(in: .whitespaces), forKey: "userName")
        UserDefaults.standard.set(birthDate, forKey: "birthDate")
        UserDefaults.standard.set(lastPeriodDate, forKey: "lastPeriodDate")
        UserDefaults.standard.set(cycleLength, forKey: "cycleLength")
        UserDefaults.standard.set(periodLength, forKey: "periodLength")
        UserDefaults.standard.set(true, forKey: "hasCompletedOnboarding")
        UserDefaults.standard.set(true, forKey: "pendingOnboardingPayload")

        withAnimation(FloAnimation.easeOutMedium) {
            isOnboardingComplete = true
        }
    }
}

// MARK: - Individual Page View
struct OnboardingPageView: View {
    let page: OnboardingPage
    @Binding var userName: String
    @Binding var birthDate: Date
    @Binding var lastPeriodDate: Date
    @Binding var cycleLength: Int
    @Binding var periodLength: Int
    @Binding var showValidationError: Bool

    @FocusState private var isTextFieldFocused: Bool

    /// True when the entered birth date implies an age under 13.
    private var ageGateFailed: Bool {
        let comps = Calendar.current.dateComponents([.year], from: birthDate, to: Date())
        return (comps.year ?? 0) < 13
    }

    private let inset: CGFloat = 30

    var body: some View {
        if page.id == OnboardingPageID.welcome {
            welcomePage
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    // One row per title line, pulled 8pt closer than the font's
                    // own line height (SwiftUI ignores negative lineSpacing).
                    VStack(alignment: .leading, spacing: -8) {
                        ForEach(Array(page.title.components(separatedBy: "\n").enumerated()), id: \.offset) { _, line in
                            Text(line)
                                .font(.floSerif(size: 36))
                                .foregroundStyle(Color.black)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(page.title.replacingOccurrences(of: "\n", with: " "))
                    .accessibilityAddTraits(.isHeader)

                    Text(page.subtitle)
                        .font(.floInter(16))
                        .foregroundStyle(Color.floInk)
                        .lineSpacing(4)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 10)

                    FloHairline()
                        .padding(.top, 24)
                        .padding(.horizontal, -inset)

                    inputArea
                        .padding(.top, 28)
                }
                .padding(.horizontal, inset)
                .padding(.top, 36)
                .padding(.bottom, FloSpacing.xl)
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
            .onAppear {
                if case .textField = page.inputType {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { isTextFieldFocused = true }
                }
            }
        }
    }

    // MARK: Welcome

    /// A nature photo card with the wordmark, then the welcome line.
    private var welcomePage: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Daily")
                    .font(.floLunaryOriginal(size: 64))
                    .foregroundStyle(Color.black)
                Text("FLO")
                    .font(.floInter(13, bold: true))
                    .tracking(1.5)
                    .foregroundStyle(Color.black)
            }
            .padding(.top, 28)
            .accessibilityElement(children: .combine)
            .accessibilityLabel("DailyFLO")

            Color.clear
                .frame(maxWidth: .infinity)
                .frame(maxHeight: .infinity)
                .overlay {
                    Image("sunsetrocks").resizable().scaledToFill()
                }
                .clipShape(RoundedRectangle(cornerRadius: FloRadius.lg, style: .continuous))
                .floShadow(FloShadow.designCard)
                .padding(.top, 28)
                .accessibilityHidden(true)

            Text(page.title)
                .font(.floSerif(size: 36))
                .foregroundStyle(Color.black)
                .padding(.top, 28)
                .accessibilityAddTraits(.isHeader)

            Text(page.subtitle)
                .font(.floInter(16))
                .foregroundStyle(Color.floInk)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 8)
                .padding(.bottom, 24)
        }
        .padding(.horizontal, inset)
    }

    // MARK: Inputs

    @ViewBuilder
    private var inputArea: some View {
        switch page.inputType {
        case .none:
            EmptyView()

        case .textField(let placeholder, let keyboardType):
            let missing = showValidationError && userName.trimmingCharacters(in: .whitespaces).isEmpty
            VStack(alignment: .leading, spacing: 10) {
                Text("NAME")
                    .font(.floInter(12, bold: true))
                    .foregroundStyle(Color.black)

                TextField(placeholder, text: $userName)
                    .font(.floSerif(size: 28))
                    .foregroundStyle(Color.black)
                    .keyboardType(keyboardType)
                    .textContentType(.givenName)
                    .autocorrectionDisabled()
                    .focused($isTextFieldFocused)
                    .submitLabel(.done)
                    .onSubmit { isTextFieldFocused = false }
                    .accessibilityLabel("Your name")

                Rectangle()
                    .fill(missing ? Color.floError : (isTextFieldFocused ? Color.floDeepTeal : Color.floButtonEdge))
                    .frame(height: isTextFieldFocused ? 2 : 1)

                if missing {
                    Text("Please add your name.")
                        .font(.floInter(13))
                        .foregroundStyle(Color.floError)
                        .transition(.opacity)
                }
            }
            .animation(FloAnimation.easeOutQuick, value: isTextFieldFocused)
            .animation(FloAnimation.easeOutQuick, value: showValidationError)

        case .datePicker:
            let isBirth = page.id == OnboardingPageID.birthDate
            VStack(alignment: .leading, spacing: 12) {
                Text(isBirth ? "BIRTHDAY" : "FIRST DAY OF YOUR LAST PERIOD")
                    .font(.floInter(12, bold: true))
                    .foregroundStyle(Color.black)

                Text(formatted(isBirth ? birthDate : lastPeriodDate))
                    .font(.floSerif(size: 28))
                    .foregroundStyle(Color.black)
                    .contentTransition(.numericText())
                    .animation(FloAnimation.easeOutQuick, value: isBirth ? birthDate : lastPeriodDate)

                DatePicker(
                    "",
                    selection: isBirth ? $birthDate : $lastPeriodDate,
                    in: ...Date(),
                    displayedComponents: .date
                )
                .datePickerStyle(.wheel)
                .labelsHidden()
                .frame(maxWidth: .infinity)
                .accessibilityLabel(isBirth ? "Birth date" : "Last period start date")

                if showValidationError, isBirth, ageGateFailed {
                    Text("DailyFLO is for ages 13 and up. Please double-check the date.")
                        .font(.floInter(13))
                        .foregroundStyle(Color.floError)
                        .transition(.opacity)
                }
            }
            .animation(FloAnimation.easeOutQuick, value: showValidationError)

        case .cycleRhythm:
            VStack(spacing: 0) {
                rhythmStepper(label: "CYCLE LENGTH", value: $cycleLength, range: 21...35,
                              accessibilityLabel: "Cycle length")
                FloHairline()
                    .padding(.vertical, 24)
                rhythmStepper(label: "PERIOD LENGTH", value: $periodLength, range: 3...7,
                              accessibilityLabel: "Period length")
                Text("Not sure? 28 and 5 are common starting points.")
                    .font(.floInter(13))
                    .foregroundStyle(Color.floInk)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 24)
            }

        case .singleSelect(let options):
            VStack(spacing: FloSpacing.sm) {
                ForEach(options, id: \.self) { option in
                    Button {
                        FloHaptics.selection()
                    } label: {
                        Text(option)
                            .font(.floInter(16))
                            .foregroundStyle(Color.black)
                            .frame(maxWidth: .infinity)
                            .floButtonShape()
                    }
                    .buttonStyle(.floPressed)
                }
            }
        }
    }

    /// Label, big serif value, and minus / plus buttons in the app's flat
    /// button style.
    private func rhythmStepper(label: String, value: Binding<Int>, range: ClosedRange<Int>,
                               accessibilityLabel: String) -> some View {
        HStack(alignment: .center, spacing: FloSpacing.md) {
            VStack(alignment: .leading, spacing: 6) {
                Text(label)
                    .font(.floInter(12, bold: true))
                    .foregroundStyle(Color.black)
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("\(value.wrappedValue)")
                        .font(.floSerif(size: 44))
                        .foregroundStyle(Color.black)
                        .contentTransition(.numericText())
                    Text("days")
                        .font(.floInter(16))
                        .foregroundStyle(Color.floInk)
                }
                .animation(FloAnimation.springSnappy, value: value.wrappedValue)
            }

            Spacer()

            stepButton(icon: "minus", enabled: value.wrappedValue > range.lowerBound) {
                value.wrappedValue -= 1
            }
            .accessibilityLabel("Fewer days")
            stepButton(icon: "plus", enabled: value.wrappedValue < range.upperBound) {
                value.wrappedValue += 1
            }
            .accessibilityLabel("More days")
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(accessibilityLabel), \(value.wrappedValue) days")
    }

    private func stepButton(icon: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button {
            FloHaptics.selection()
            action()
        } label: {
            FloIcon(icon, size: 18)
                .foregroundStyle(Color.floDeepTeal)
                .frame(width: 44)
                .floButtonShape()
        }
        .buttonStyle(.floPressed)
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.4)
    }

    private func formatted(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "MMMM d, yyyy"
        return f.string(from: date)
    }
}

#Preview {
    OnboardingView(isOnboardingComplete: .constant(false))
}
