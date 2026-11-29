# DailyFLO — Project Context for Claude

This file gives you (Claude) the context you need to be immediately useful in this iOS project. Read it on every session. Treat the planning docs referenced at the bottom as the source of truth for anything not covered here.

## Project location & hygiene (read first, enforce every session)

On May 20, 2026 this project nearly lost untracked work because two out-of-sync copies existed (one in Dropbox, one in `~/Developer/DailyFlo`) and tooling wrote to different copies. These rules exist to prevent a recurrence. **Follow and reinforce them.**

1. **Canonical location is `~/Developer/Personal/DailyFlo/` ONLY.** (Moved from `~/Developer/DailyFlo/` in July 2026 when the folder was split into Personal/ and Ninety/.) Never create, edit, or open a copy of this project inside any cloud-synced folder (Dropbox, iCloud Drive, OneDrive, Google Drive). Cloud sync corrupts `.xcodeproj` files and silently spawns duplicate copies. If you ever detect the project running from a synced path, STOP and flag it to Jonathan immediately — do not write files.

2. **At the start of every session,** verify you're operating on `~/Developer/Personal/DailyFlo/` and run `git status` so you and Jonathan both know what's uncommitted before making changes. If something looks like it's in a different location, surface it before proceeding.

3. **Git is the source of truth; GitHub is the backup.** Remote: `github.com/jonathankbowden/DailyFlo-iOS-app`. Commit often. Untracked files are the only files that can truly vanish — so when you create or substantially edit Swift files, remind Jonathan to commit them (even to a WIP branch) rather than leaving them untracked.

4. **End-of-session ritual.** After any meaningful work, prompt Jonathan to commit and push:
   ```
   git status
   git add -A
   git commit -m "..."
   git push
   ```
   The goal: never end a session with hard-to-recreate work uncommitted. Worst case should be losing the current session, never days.

   **Then sync the Trello board (standing instruction from Jonathan, Sept 7, 2026).** The DailyFLO board (`https://trello.com/b/…/dailyflo`, lists Backlog → Up Next → In Progress → Blocked → Done) is the live execution tracker again. At the end of every session: move each finished card to Done with a dated one-line comment naming the commit or verification; move the next day's card into In Progress; add a card for any new gap or decision surfaced, with a "DECISION NEEDED" comment when it's Jonathan's or Brittany's call; and update due dates if the 30-for-30 schedule slipped. Use the Trello MCP tools (`trelloReadCard list_by_board`, `trelloWriteCard move/add_comment/create`). Never delete cards; archive duplicates. CLAUDE.md stays the source of truth for *state*; Trello is the source of truth for *what's next*.

5. **No lingering duplicate copies.** There should be exactly one working copy of this project. If a second copy appears, consolidate to `~/Developer/Personal/DailyFlo/` and archive/delete the other — don't leave two live copies that can drift.

6. **`.gitignore` must keep build artifacts and secrets out of git.** `SupabaseConfig.xcconfig` (real credentials) is gitignored; `SupabaseConfig.xcconfig.example` is committed. DerivedData, build products, and `.DS_Store` stay ignored.


## What DailyFLO is

A subscription iOS app for women across a wide age range (teens through women in long marriages, including post-menopause as a v1.x audience). Combines cycle tracking, daily emotion journaling, integrated meditation with music, and a partner/parent share loop. Faith-informed in tone and worldview, not explicitly evangelical. Visual identity is soft neutrals and nature tones — no pinks/purples, no body imagery.

Founded May 2026 by Jonathan Bowden and his wife Brittany Bowden (50/50). Bootstrapped. **Current target: submit to App Review November 29, 2026** via the November "30 for 30" cadence (~30 min/day, Nov 1–30, day N = Nov N; TestFlight build at the end of each week). The July 1 and September 29 targets both passed during capacity crunches; the November plan is the active one.

The Bowdens also operate a separate design partnership called **Kreathaus**. Keep DailyFLO IP cleanly separated from Kreathaus work.

## Stack

- **iOS app:** Swift, SwiftUI (iOS 17+ idioms — `@Observable`, modern concurrency)
- **Backend:** Supabase (Postgres, Auth, Storage)
- **Subscriptions:** RevenueCat + Apple StoreKit
- **Analytics:** PostHog
- **Crash reporting:** Sentry
- **Future:** Cloudflare R2 for audio CDN (post-launch)
- **Music for meditations:** Suno Pro generated + originals from a church musician (hybrid model)

## Current build state (as of November 17, 2026 — `CURRENT_PROJECT_VERSION` is **build 20**. Week-3 instrumentation work landed on daily `nov/*` branches that fast-forward-merge into `main` for archiving.)

### What's real and wired

- **Partner share is real end to end (wired in September).** The whole loop is wired to Supabase and verified on the simulator with two accounts — **not yet tested on two real phones (that's Nov Day 10).**
  - **Invite:** `PartnerManager.ensurePendingInvitation()` writes an `invitations` row with a client-minted `FLO-XXXXXX` code (unambiguous alphabet, 30-day expiry). "Share Code" opens the system share sheet (`InviteShareSheet` wraps `UIActivityViewController`; SwiftUI's `ShareLink` has no completion callback) with a first-person message and the code.
  - **Accept:** the supporter types the code; `acceptInvitation(code:)` calls the `accept_invitation` RPC, which validates, inserts `partner_relationships`, stamps `invitations.accepted_at`, and settles `profiles.role` (tracker → supporter if no cycles, tracker → both if some). Errors are named (`invitation_not_found`, `invitation_expired`, `invitation_already_accepted`, `own_invitation`) and mapped to copy in `PartnerError`.
  - **Read:** `ConnectView` derives its state from the DB on every open (`syncStatus`): active relationship → connected, open invitation → pending, else not connected. The sample "Sarah" partner and the DEBUG "Demo: Show Connected" button are gone. `SupporterHomeView` renders from `SupporterSnapshot` (tracker name, permission-gated phase inputs); the phase is computed with `CycleManager`'s static math so both phones agree.
  - **Permissions + disconnect:** the "…" on the connected card opens `PartnerOptionsSheet`. v1 exposes exactly one switch, "Share my current phase" (`show_current_phase`), because it is the only permission anything renders yet; the other eight keys stay stored. Either side can disconnect; it's a soft end (`ended_at`), never a delete.
  - **Server functions** (all SECURITY DEFINER, granted to `authenticated` only, in `supabase/migrations/2026091[0-3]_*.sql`): `accept_invitation`, `my_partner_relationships`, `supporter_snapshot`, `update_partner_permissions`, `disconnect_partner`. Client code never reads `invitations` or `profiles` across users directly — RLS only exposes your own rows, so any cross-user read goes through one of these.
  - **Permission keys are settled** on the app's `show_*` / `notify_*` names (see `PartnerManager.defaultPermissions`). `partner_has_permission` was redefined (Sept 13 migration) to read those and to alias the older `view_*` spellings the July RLS verification script assumed, so existing policies keep working. Its parameter names `(tracker_id, supporter_id, permission_key)` cannot change — `CREATE OR REPLACE` refuses.
  - **Email choices (Nov 28, 2026):** once connected, Profile → SYNC shows the partner's card (photo kept on the phone only; the pencil changes it or opens sharing & disconnect) and option cards for what the partner gets by email: each phase beginning, a few days before a period, and general relationship tips (`PartnerEmailOption`, `PartnerSyncView`, Brittany's Figma 15:4422). Each is a `notify_*` key saved through `update_partner_permissions`; missing keys fall back to the older `notify_on_phase_change` / `notify_on_period_start`. **Nothing sends these emails yet** — that needs the email sender and a scheduled job.
  - **Not yet:** the full loop hasn't run on two real phones — that's Nov Day 10, and it's the main open risk on partner share. Notifications (`notify_*` keys) are stored but nothing sends them. The support-tip copy for menstrual/ovulation/luteal in `SupporterTips` is a draft for Brittany to edit.

- **Auth is real.** Sign in with Apple (native button + direct ASAuthorizationController), Google, and email — email is **passwordless OTP** via `signInWithOtp` (June 10 decision; the password path is kept hidden for App Review). All sign-in methods flow through one central auth loop. Apple full name persisted; revoked/existing-account cases handled; display_name never derived from email.
- **Cycle and journal sync to Supabase.** `CycleManager` → `profiles` + `cycles`; `JournalManager` → `emotion_entries`. **Several entries per day (Nov 28, 2026)**: each carries its own time mark in `entry_at` (timestamptz; SAVE stamps it), a calendar date with entries opens `JournalDaySheet` (the day's stack + ADD ANOTHER ENTRY), and the + always starts a new entry. On the Journal feed, a day with several entries shows the newest card on top with the next two fanned out behind it at Brittany's Figma angles, 6.66° and 15.8° (`feedCard` / `stackBackCard`, Figma node 2529:7457). Under a day's entries, `JournalDaySheet` shows a "YOUR DAY" reflection (`DaySummary`, fixed on-device copy: phase, the founders' faith-informed feeling definitions, a gentle word on symptoms, a self-care tip; never diagnosis or medical advice, and only suggests checking in with a doctor for a short list of symptoms). `JournalDaySheet` rows show a photo preview on top of each entry (photo-left and photo-right rows were tried on Nov 28 and dropped). Migration `20261128_entries_time_symptoms_feelings.sql` must be applied before a build with it ships. UserDefaults remains the local cache layer. Onboarding persists via deferred write on first authed launch; the birth date (13+ gate) is the only hard requirement for that push — **a missing display name must never block it** (Sept 6 fix: it used to, which silently dropped the initial `cycles` row for Sign in with Apple users whose name never arrived). `refresh(userId:)` backfills the initial cycle when the server has none but the device has a period date.
- **Writes are offline-safe (persisted queues).** Both journal and cycle writes go through a per-user `PendingWriteStore`-backed queue (`JournalWriteQueue` / `CycleWriteQueue`): the local cache updates immediately, the op is persisted, and it replays — insert-as-**upsert** on id so a retry can't duplicate — on app foreground, network return (`NWPathMonitor`), sign-in, and at the start of each `refresh()`. `refresh()` re-applies anything still pending on top of the server rows before publishing, so a round-trip never drops unsynced work. Cycle rows use a deterministic id from (user, start_date) for the same idempotency. Both queues are cleared on sign-out and account deletion.
- **Journal entry photos back up to Storage.** Optional user photos upload to the private `journal-photos` bucket at `<uid>/<entryId>.jpg` (capped 2048px JPEG), with the key in `emotion_entries.photo_path`; a new install/phone restores them in the background on `refresh()`. Upload/delete ride the same offline queue. `JournalEntryView` offers **delete entry** (header trash + confirm) and **remove photo** (editor menu); deletes remove the Storage object, cleaned via the Storage API. Policies + column in `supabase/migrations/20261117_journal_photos.sql` (bucket must be created private by hand).
- **Account deletion is real (Guideline 5.1.1(v)).** Profile → Settings → "Delete Account" → `AccountDeletion.deleteAccount()`: purges the user's Storage photos via the API, clears both pending queues, calls the `delete_my_account()` SECURITY DEFINER RPC (erases the auth row + every owned row via `auth.uid()`), RevenueCat logout, local-cache wipe, sign-out → onboarding. Shows Apple's "deleting won't cancel your App Store subscription" notice + Manage Subscription when Pro. `supabase/migrations/20261115_delete_my_account.sql`.
- **Meditation catalog is Supabase-driven + streams from Storage.** Pause reads active rows from `meditations` (one per theme × 5/10/60) via `MeditationCatalog` (disk-cached, bundled fallback offline); each slot's `audio_path` streams from the private `meditations` bucket via `StreamAudioEngine` (AVQueuePlayer + AVPlayerLooper, signed URLs, 8s fallback to bundled/synth), with background playback + lock-screen Now Playing/remote commands. Migrations `20261114_meditation_catalog.sql` / `20261115_meditations_storage_read.sql`; Pause lays the 5 / 10 / 60 columns on one draggable plane (`MeditationPlane`, Nov 28, 2026): drags move freely in any direction, release snaps to the column past 50% and keeps the shared vertical position; five `-10.m4a` Mozier tracks are live, the rest fall back to the bundled loop until uploaded.
- **RevenueCat is live end to end.** SDK integrated, purchases work, `linkUser`/`unlinkUser` in `SubscriptionManager` tie the RevenueCat customer to the Supabase auth UUID from the central auth loop. The `revenuecat-webhook` Supabase Edge Function is **deployed and verified** (first 200 received Sept 1); webhook wired in the RevenueCat dashboard for both environments.
- **RevenueCat Transfer behavior is deliberately "Keep with original App User ID."** Subscriptions do NOT follow identified→identified account switches — this is a shared-device safety decision for our couple and parent-teen audiences (one person's sub shouldn't unlock for whoever signs in next on the same phone). The `revenuecat-webhook` `TRANSFER` handler (Day 3, Sept 3) exists for the **anonymous→identified merge** case (purchase-then-sign-in, and the `linkUser` race that dropped early sandbox purchases), which RevenueCat always transfers regardless of this setting. It re-syncs the identified user's state from the RC REST API (`REVENUECAT_API_KEY` secret). Do not "fix" account switches by flipping this setting — the current behavior is intended.
- **UI shell is polished and complete.** Flow is Splash → onboarding → sign-in → main. **Onboarding is five screens** (`OnboardingView`): welcome, name, birthday (13+ gate), last-period date, cycle rhythm (cycle length + period length on one screen) — then sign-in. Restyled Nov 28, 2026 to match the app: back arrow + STEP N OF 4 + FLO, thin progress line, left-aligned serif title, hairline, quiet inputs (underlined name field, date wheel under the chosen date, minus/plus steppers for cycle rhythm), one outlined CONTINUE button; pages change by button only, so the 13+ gate can't be swiped past. **There is no Home dashboard (`HomeView` is deleted).** The main screen is a **five-slot custom bottom bar: Calendar · Journal · [+] · Profile · Pause**, where the center button sits in a cut-out notch (`FloTabBar`/`FloTabBarShape` in `ContentView.swift`) and changes with the tab (Nov 28, 2026): plus on Calendar and write (Feather edit-3) on Journal both start a journal entry, add-partner (Feather user-plus) on Profile opens its SYNC section, and shuffle (Lucide) on Pause opens the next meditation at the selected length. Logging a period now starts only from the calendar's phase view. **Calendar is the launch tab** (`selectedTab = 0`) and the app's home. Design system (`DesignSystem.swift`) is mature — use its tokens, never hardcode design values.
- **Paywall is a single hard gate.** `ContentView.evaluateProGate()` runs once per launch right after onboarding + sign-in; if the user isn't Pro it presents `PaywallView` in a sheet that **can't be swiped away and has no ✕ (`canClose: false` + `.interactiveDismissDisabled()`)** — entitlement is the only exit (when `isPro` flips, the sheet drops). The gate still shows **Restore purchases** and **"I have a code"** (Apple Offer Code redemption via SwiftUI `.offerCodeRedemption`, completed through `SubscriptionManager.completeOfferCodeRedemption(_:)`) so nobody is trapped. `PaywallView(canClose:)` defaults to `true`, so any non-gate presentation keeps the ✕.
- **Cycle math works.** Phases, next-period prediction, day-of-cycle, month calendar generation.
- **Voice entry exists.** `VoiceEntryView` + `SpeechRecognizer` — feature flag candidate if it gets flaky.
- **Supabase backend is complete.** 10 tables with RLS on every one; migrations live in `supabase/migrations/` (see schema section).
- **Privacy manifest** (`PrivacyInfo.xcprivacy`) is in the target (Week 1). **Fake journal seed removed; dev tools gated behind `#if DEBUG`** (Week 1).

### What's still missing (the November punch list)

- **Partner share not yet verified on two real phones** — Nov Day 10. Run the test-data cleanup (below) before Brittany's first real accept.
- **Church-musician access codes** not wired yet; only five meditation tracks (`-10.m4a`) are uploaded, the rest stream-fallback to the bundled loop until Mozier's full delivery lands.
- **No SMTP sender, no Sentry, no PostHog** — remaining Week-3 instrumentation.
- **No tests.**
- **Partner notifications** (`notify_*` permission keys) are stored but nothing sends them.

### Test data in production Supabase (as of Sept 6)

Three Jonathan-ish accounts exist and are fine to leave: the Apple one on the phone (display_name "Jonathan", set by hand in SQL on Sept 5), an email OTP one ("Jo", `jonathan.k.bowden@gmail.com` — Apple's private relay means the two never linked), and the supporter `jonathan.k.bowden+test@gmail.com` (Gmail plus-address; Supabase treats it as a separate user, role = supporter). Before build 17 goes to Brittany, end the test relationships and free the codes:

```sql
update partner_relationships set ended_at = now() where ended_at is null;
update invitations set accepted_at = null where accepted_at is not null;
```

To act as a specific user in the SQL editor (e.g. to accept a code without a second device), look the id up **before** switching role — `authenticated` can't read `auth.users`:

```sql
begin;
select set_config('request.jwt.claims',
  json_build_object('sub', (select id::text from auth.users where email = '<email>'), 'role', 'authenticated')::text, true);
set local role authenticated;
select * from accept_invitation('FLO-XXXXXX');
commit;
```

## Locked product decisions (Week 1, May 18–19, 2026)

These are settled — don't re-litigate them in suggestions:

- **Partner share ships in v1.** Not deferred. It's the core differentiator and the growth loop.
- **Single parameterized onboarding flow**, not branched by age. Captures age early, adapts subsequent screens.
- **13+ age gate.** No parental consent flow for v1. Under-13 use case revisits in v1.x.
- **BBT (basal body temperature) is in v1** as an optional simple field on `cycle_entries`. Framed as body literacy, not fertility tracking. No fertile-window predictions from it.
- **Symptoms are back, on journal entries (Nov 28, 2026 — reverses the May 26 "never ask for symptoms" rule at Jonathan and Brittany's request).** Each journal entry has an optional Symptoms checklist (`SymptomPickerSheet`, list in `SymptomCatalog.swift` — the founders own the labels), stored as `emotion_entries.symptoms text[]`. 52 labels in eight groups as of Nov 28, Head & body first. Still nothing on cycle logging; `cycle_entries.symptoms` stays vestigial.
- **Never ask for cycle flow / "heaviness" (locked May 26).** No light/medium/heavy selector. (One exception the founders asked for on Nov 28, 2026: "Heavy bleeding" is a plain checkbox in the journal Symptoms list. It is not a flow scale.) The `FlowLevel` enum + `FlowLevelButton` in `LogCycleView.swift` are being removed. The `cycle_entries.flow` column becomes vestigial. Net effect: v1 cycle logging = **period start date + optional BBT only**. This deliberately differentiates DailyFLO from clinical trackers (Flo, Clue).
- **No pinks or purples (reinforced May 26).** They read as stereotypically "female." Reject pink/purple even as accents. Palette stays soft neutrals + nature tones (floCream / floSage / floCharcoal / floGray / floMint + phase colors).
- **Legal entity:** DailyFLO LLC (Colorado, formed May 18). Apple Developer Program Individual → Organization conversion pending DUNS.
- **Music approach:** Suno Pro for the library + a church musician for signature originals (hybrid). Suno Pro plan required for commercial rights.
- **Feelings (changed Nov 28, 2026):** the founders' own list of nine — **joy, love, grief, fear, anger, shame, hope, gratitude, guilt** (`CoreEmotion.selectable`, in that order) — replaces Chip Dodd's eight. Entries saved earlier with glad / sad / hurt / lonely keep that word (legacy cases in `CoreEmotion`, still allowed by the CHECK constraint, never offered in the picker). `CoreEmotion.init(from:)` also reads the four renamed display words (Angry, Afraid, Ashamed, Guilty) so caches and queued writes survive the update.

## UI decisions since May

- **Journal base view (locked June): simple vertical feed, "Option B."** The omni-scroll 2D day-card calendar grid ("Option A") is **parked to v2 — do not re-pitch it.** v1 journal is a straightforward vertical feed of entries.
- **Tab bar + home (current, built):** five-slot custom bottom bar — **Calendar · Journal · [+] · Profile · Pause** — with **Calendar as the default-selected launch tab** and the app's home. There is **no Home dashboard** (`HomeView` deleted; it was never reinstated). The [+] is the centered FAB in a cut-out notch and opens a new journal entry. (This supersedes the May 26 "Profile-as-landing" sketch.) Still verify against `ContentView.swift` if in doubt.
- All UI work honors the locked design constraints: no flow/heaviness selector, no pinks/purples. (Symptoms were allowed on journal entries on Nov 28, 2026.)

## Supabase schema (live; migrations in `supabase/migrations/`)

All 10 tables exist in the live Supabase project with full RLS:

- `profiles` — one per auth.users, with `life_stage` enum, timezone, temperature_unit, notification_preferences
- `cycles` — one per menstrual cycle
- `cycle_entries` — daily logs (flow, symptoms, **basal_temp_f**, notes)
- `emotion_entries` — journal entries, several per day (primary_emotion from the nine feelings plus four legacy values, intensity 1–5, `entry_at` time stamp, `symptoms text[]`, photo_path, voice_note_url)
- `meditations` — admin-managed catalog (composer, license_type for hybrid music model)
- `meditation_sessions` — playback history
- `partner_relationships` — tracker ↔ supporter with JSONB permissions; **`ended_at` (Sept 13)** marks a disconnect. "Active" = `status = 'active' and ended_at is null` — every partner function checks both.
- `invitations` — pending invites with short codes (`tracker_user_id`, `invitation_code`, `relationship_type`, `proposed_permissions`, `expires_at`, `accepted_at`)
- `subscriptions` — local mirror of RevenueCat data
- `auth.users` — Supabase-managed

Plus a `partner_has_permission(tracker_id, supporter_id, permission_key)` SQL function used by RLS policies on cycles, cycle_entries, emotion_entries (redefined Sept 13 to read the app's `show_*` keys and alias the older `view_*` names). And a trigger on `auth.users` that auto-creates a `profiles` row on signup.

Partner-share RPCs (Sept 10–13 migrations, all SECURITY DEFINER, `authenticated` only): `accept_invitation(p_code)`, `my_partner_relationships()`, `supporter_snapshot()`, `update_partner_permissions(p_relationship_id, p_permissions jsonb)`, `disconnect_partner(p_relationship_id)`. Named errors are raised with `raise exception '<snake_case>'` and mapped in `PartnerError(rpcMessage:)`.

Since June: `subscription_webhook_events` table + five webhook columns on `subscriptions` (June 3 migration, applied to prod Sept 1). The `revenuecat-webhook` Edge Function lives in `supabase/functions/` and is deployed. The `REVENUECAT_API_KEY` secret it reads is a **V1** RevenueCat secret key (the function calls `/v1/subscribers`); it was rotated Sept 5 after the old one appeared in a screenshot.

**Applying migrations:** paste the file into the Supabase SQL editor and Run (the editor runs the whole file as one transaction, so a failure applies nothing). Every migration in this repo is re-runnable.

**⚠️ Hard-won lesson (Sept 1):** on this Supabase project, **new tables do NOT automatically get `service_role` access.** Every migration that creates a table must include explicit `GRANT` lines for `service_role` (see `20260901_grant_service_role_subscriptions.sql`), or Edge Functions will fail with "permission denied."

**Full schema spec:** `/Users/jonathanbowden/Documents/Claude/Projects/Daily flow app/dailyflo-supabase-schema.md`

## Supabase credentials

- **Project URL:** `https://ntyxfqwrtqscmdefbyfc.supabase.co`
- **Publishable key:** Stored in 1Password / locked Notes labeled "DailyFLO Supabase credentials". Safe to use in iOS client code.
- **Secret key:** Stored in locked Notes. **Never use in iOS code, never commit to git.** Server-side only.

When integrating the SDK, read credentials from a `.xcconfig` file or `Info.plist` that is gitignored — never hardcode them in source files.

## Auth decisions (current)

- **v1 auth = Sign in with Apple, Google, and passwordless email OTP** on a unified "Continue with" screen. Apple listed first (privacy positioning + App Store Guideline 4.8).
- **Meta (Facebook Login) is OUT for v1** (decided Sept 1, 2026). Remove or keep-hidden any Meta button stubs; don't build the provider config.
- Email is `signInWithOtp` — no password at signup. A password path exists but stays hidden for App Review. Phone OTP deferred to v1.x.
- **Account deletion (Guideline 5.1.1(v))** lives in Profile → Settings → "Delete Account": `AccountDeletion.deleteAccount()` calls the `delete_my_account()` SECURITY DEFINER RPC (erases the caller's auth row + every owned row via `auth.uid()`), then RevenueCat logout + local-cache wipe + sign-out → onboarding. **Every new user-owned table MUST be added to `delete_my_account()`** (`supabase/migrations/20261115_delete_my_account.sql`), or its rows orphan on deletion.

## Next engineering work — the November "30 for 30" plan (Nov 1–30, 2026)

One finishable ~30-minute task per day; day N = November N. Target: **submit to App Review Nov 29.** Shape of the month:

1. **Week 1 — original design:** land the Summer-2026 restyle on the core screens (Calendar home, shared `ScreenHeader`, pinned custom tab bar, paywall hard gate + Offer Codes). This is where the current branch work sits.
2. **Week 2 — partner share on two real phones** (the Day 10 verification), **meditation catalog/streaming**, and **church-musician access codes**.
3. **Week 3 — instrument & finish:** account deletion, SMTP sender, Sentry, PostHog, offline journal write queue, photos → Storage.
4. **Week 4 — submit:** compliance pass, remaining schema into version control, store listing, App Review prep, fresh-phone walkthrough, fix what testers hit, **submit for App Review Nov 29.**

## Conventions

- **SwiftUI everywhere.** No UIKit unless absolutely necessary. (Current exception: `InviteShareSheet` wraps `UIActivityViewController` because `ShareLink` gives no completion callback.)
- **Cross-user reads go through a SECURITY DEFINER RPC**, never a client-side select. RLS exposes only your own `profiles` / `invitations` rows; the partner functions above are the pattern. Grant to `authenticated`, revoke from `public` and `anon`, and `set search_path = public`.
- **Never derive a display name from an email**, and never require a name: the app greets neutrally without one, and no sync path may refuse to run because it's empty.
- **`@Observable` for ViewModels** (iOS 17+ pattern, not the older `ObservableObject`).
- **Use design tokens** from `DesignSystem.swift`. Never hardcode spacing, radius, colors, or animation values.
- **Custom font:** Display text uses `lunary-free.otf` — exposed via `Font.floSerif(size:)` helpers in DesignSystem.
- **Haptics:** Use `FloHaptics.light()`, `.medium()`, `.success()`, `.selection()`, etc. — don't call `UIImpactFeedbackGenerator` directly.
- **One FAB pattern.** The centered green FAB in the tab bar is the journal entry trigger. Don't add more FABs.
- **Soft delete in DB:** When migrating to Supabase, use `deleted_at` patterns, not hard deletes. Schema is set up for it.
- **Don't commingle with Kreathaus.** Any code or content for DailyFLO is owned by DailyFLO LLC (per the Operating Agreement). If you find yourself writing something that could belong to either business, flag it for Jonathan.

## Working principles (locked May 27, 2026)

- **"Functional" is NOT the quality bar.** Finished work must look right and feel right, not just compile. "Works with a misalignment that snaps on scroll," "works with a flicker," "works but…" — that's a bug to fix, not a stopping point.
- **When a bug points at a structural cause, fix it structurally on the FIRST attempt.** Nested ScrollViews, gesture conflicts, LazyVStack + scrollPosition layout races, or any known-unreliable SwiftUI combo: do the architecturally-correct rewrite from the start. Do NOT iterate one-line patches hoping they land.
- **One failed patch = stop and reassess.** After the first patch attempt that doesn't fully fix the issue, STOP. Name the structural root cause. Propose the rewrite. Then execute. Do not try another speculative patch.
- **Respect Jonathan's tokens and time.** He can see the trail of attempts and the token spend. Past the first failed patch, the only acceptable next message is "here is the root cause and the correct fix" — not "let me try X."

## Where to find more

For anything not covered here, these planning docs in the workspace folder have the full context:

- `/Users/jonathanbowden/Documents/Claude/Projects/Daily flow app/dailyflo-knockout-list.md` — week-by-week checklist for the rest of the sprint
- `/Users/jonathanbowden/Documents/Claude/Projects/Daily flow app/dailyflo-weekly-calendar.md` — narrative version of the sprint plan
- `/Users/jonathanbowden/Documents/Claude/Projects/Daily flow app/dailyflo-supabase-schema.md` — full schema design with reasoning
- `/Users/jonathanbowden/Documents/Claude/Projects/Daily flow app/dailyflo-week1-decisions.md` — all six week-1 decisions with rationale
- The Google Doc "DailyFLO – PLAN – May 2026" — canonical business plan, decisions log, launch checklist

## Important non-obvious facts

- Brittany handles music evaluation, brand voice, and is a co-decision-maker on product
- The two named audience segments are teen-and-mom pairs and married couples seeking attunement
- Mercury is the LLC's bank (online-only, no cash deposits — there are none to deposit)
- DUNS request was submitted via Apple's developer portal May 18; awaiting D&B issuance
- App Store seller name will currently be "Jonathan Bowden" (Individual account) until Org conversion completes (~3 weeks out)
- The app no longer uses Chip Dodd's eight emotions (Nov 28, 2026: the founders set their own nine). Any outreach to him is still Brittany's call.

---

If anything in this file is wrong or out of date when you read it, surface that to Jonathan rather than acting on stale information.
