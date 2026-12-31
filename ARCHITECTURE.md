# array 0.1 — design and implementation notes

## Agreed scope

Personal-device MVP: named lists and plain multiline text items, full manual CRUD, newest-first items, unique names ignoring case and whitespace, deletion confirmation, voice-only item creation, exact/strong fuzzy list matching, failure without clarification when no clear destination exists, and a spoken post-save readback of text plus destination. Watch capture needs the phone nearby. No reminders, completion state, accounts, hosting, semantic model, categories, reordering, sharing, or App Store submission.

Working UX: a calm native SwiftUI list browser, full text rows, a bottom “Add a thought” action, a focused multiline editor, destructive confirmations, Dynamic Type/system colors, and accessibility labels. There are no custom animations; the layout uses system navigation behavior. The visual design has not been rendered on an Apple device here.

## Components

- `Shared/Core.swift`: Codable domain objects, command parser, conservative matcher, and atomic local persistence. Stable UUIDs keep identity independent of names. A schema version prevents silently opening an unknown future format.
- `iPhone/GatherApp.swift`: SwiftUI navigation, CRUD, empty/error states, and voice guidance. Reads snapshots; mutations go through GatherStore.
- `Shared/CaptureIntent.swift`: same App Intent contract in iPhone and Watch. The phone saves directly; the Watch forwards to the phone. Returns a string plus Siri dialog only after confirmed persistence.
- `iPhone/PhoneBridge.swift`: activates WatchConnectivity at app launch, including background launch, and handles capture messages.
- `Watch/WatchBridge.swift`: bounded activation wait, request/reply transport, timeout, and explicit uncertainty on transport failure.
- `Watch/GatherWatchApp.swift`: small system-dictation capture UI with spoken feedback and safe retry using the same request ID.

The iPhone is the only authoritative store. Watch receives no list replicas and does no offline queuing. Both UI and voice use the same mutation logic. No App Groups entitlement or separate intent extension is used; intents execute in the app target. There are no third-party libraries or API credentials.

## Persistence decisions

The JSON file is read and modified under a process-wide recursive lock and written atomically. Reloading before every mutation avoids overwriting newer Siri/Watch changes with stale UI state. No database migration is needed at this scale. Corrupt or unknown-version files fail closed, rather than being replaced with an empty store. iOS file protection is complete-until-first-user-authentication so data can be used while locked after the first unlock following reboot.

That protection setting supports the requested capture behavior but is a deliberate tradeoff: a person able to invoke allowed Siri actions on the locked device may add items. The MVP exposes no read-list voice action. Review the device’s Siri-lock settings to match the desired behavior.

Capture receipts retain 200 recent request IDs for Watch retry deduplication. No content deduplication occurs: identical thoughts spoken twice are allowed. A reply can be lost after persistence, so transport failure is not proof of failed saving. Direct Siri re-invocation has a new ID and cannot safely infer whether it is a retry.

The store posts a notification after mutations; the phone also reloads on foregrounding. Disk failure prevents returning success. No telemetry or private-content logging is included.

## Matching and command grammar

Exact normalized name wins only if unique. Fuzzy matching uses normalized edit similarity of at least 0.82 and a margin of at least 0.12 above the next candidate. Names shorter than five characters require exact matching. Case, diacritics, punctuation, and whitespace are normalized for matching; uniqueness is only case/whitespace based, as agreed. If two names normalize identically (for example A-B and A B), voice matching refuses to guess.

Input grammar: `[Add] <text> to my list <name>`; `in`, omission of `my`, and trailing sentence punctuation are also accepted. The final explicit list delimiter splits text and destination. This is deliberately not arbitrary natural-language understanding; commands using other grammar may fail. Text is retained as transcribed by Apple, with outer whitespace removed. List names that themselves contain the delimiter “to my list” are not reliably supported by this grammar; avoid them during the pilot.

The documented initial Siri invocation asks for the full command in a second turn. Missing input may prompt for the command; an ambiguous destination never prompts for a choice. One-shot free-form Siri routing is an open product requirement, not claimed complete.

## Future milestones

1. Prove this build on Todd’s iPhone and Watch. Compile, run domain tests, exercise CRUD, then validate locked-phone capture and readback.
2. Add item reordering (explicit order field, not timestamp mutation) and categories (stable category IDs scoped to a list).
3. App Store release: onboarding, wider device/OS testing, accessibility review, data export/recovery decisions, privacy disclosures, icon review, signing/distribution, and review requirements.
4. Sharing: choose backend, account/ownership model, permissions, offline sync, conflict strategy, and deletion semantics. UUID identity and a distinct storage layer help, but collaboration will require real schema and architecture work.

## References

- https://developer.apple.com/documentation/appintents/appshortcutsprovider
- https://developer.apple.com/videos/play/wwdc2022/10170/ — initial arbitrary String input limitation in App Shortcut phrases; device behavior must be checked on the installed OS.
- https://developer.apple.com/documentation/appintents/appintent/authenticationpolicy
- https://developer.apple.com/documentation/watchconnectivity/wcsession/sendmessage(_:replyhandler:errorhandler:)
- https://developer.apple.com/help/account/basics/about-your-developer-account
- https://support.apple.com/guide/watch/shortcuts-apd99050d435/watchos
