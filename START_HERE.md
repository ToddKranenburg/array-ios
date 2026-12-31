# array — first device test

array is a native, local-first iPhone list app with a companion Apple Watch capture app. Internal Xcode target and scheme names still use Gather.

## Status — read first

The source and Xcode project are implemented. This package was generated in a Linux environment without Swift, Xcode, Apple SDKs, an iPhone, or an Apple Watch. **It has not been compiled or run on Apple devices.** Project references, property lists, assets, and scheme structure have been checked. The included Swift tests still need to run on your Mac. Treat this as the first engineering build, not a verified release.

The first critical validation is voice capture from your Watch while the phone stays locked. The Watch implementation is included; that outcome is not yet proven.

The reliable invocation design is two turns:
1. “Hey Siri, capture with array.”
2. When asked what to capture: “Add a neighborhood tool library to my list Business Ideas.”

The app does not promise that Siri will route arbitrary one-sentence requests such as “Add X to my list Y” directly to array. A complete command can be supplied to the action through Shortcuts, but Siri controls initial routing. This is a known gap from the original ideal interaction, not a completed acceptance criterion.

## Cloud build (iPhone-only workflow)

For testing without a Mac, use the repository’s Codemagic workflow in `codemagic.yaml`; see `README.md`. The Mac instructions below remain useful for local debugging.

## What you need for local Xcode development

- A Mac with a recent Xcode that supports the iOS/watchOS versions on your devices. Install Xcode from the Mac App Store; launch it and let it install its components and the iOS/watchOS platforms.
- An iPhone running iOS 17 or later. Companion requires watchOS 10 or later.
- Your Apple Account. A free Personal Team is sufficient to try local development; its provisioning expires after seven days. No hosting subscription or API key.
- For Watch tests: a paired Apple Watch and iPhone nearby, with Bluetooth/Wi-Fi enabled.

## 1. Open and sign the project

1. Unzip the download on your Mac.
2. Open **Gather.xcodeproj**, not Package.swift. No Homebrew, XcodeGen, CocoaPods, or external package dependencies are required.
3. In Xcode Settings → Accounts, add your Apple Account if needed.
4. Select the blue Gather project in the navigator. Select the **Gather** target → Signing & Capabilities. Keep “Automatically manage signing” on and select your team.
5. Confirm the bundle identifier is `com.toddkranenburg.array`.
6. Select **GatherWatch** target. Choose the same team and set its bundle identifier to your phone identifier plus `.watchkitapp`, e.g. `com.toddkranenburg.array.watchkitapp`.
7. Open **Watch/Info.plist**. Change `WKCompanionAppBundleIdentifier` to the exact iPhone identifier from step 5.

Do not regenerate the project after making signing changes: the generator would reset project settings.

## 2. Install the iPhone app

1. Connect your iPhone to your Mac, unlock it, and accept “Trust This Computer” if asked.
2. Enable **Settings → Privacy & Security → Developer Mode** on the iPhone if Xcode requires it. Follow the restart/confirmation prompts.
3. In Xcode’s top toolbar, choose scheme **Gather**, then your physical iPhone as the destination.
4. Click Run (▶ or Command-R). Let Xcode finish pairing, building, and installing.
5. If iOS asks you to trust the developer, follow the prompt under Settings → General → VPN & Device Management.
6. array should open with an empty list screen. Create **Business Ideas** and **Books to Read**.

If Xcode shows a compile or signing error, capture the first red error’s full text (not just “Build failed”) and send it back. Include your Xcode, iOS, and watchOS versions. Do not delete an installation containing data just to troubleshoot signing.

## 3. Test the basic app (about five minutes)

- Create `Business Ideas`; try creating ` business   ideas ` again. It should reject the duplicate.
- Open Business Ideas, add two thoughts; newest should be at the top.
- Add an item with several paragraphs. Tap it, edit it, and save; editing should not reorder it.
- Cancel an edit after changing text; array should ask before discarding.
- Close and relaunch array. Items should remain.
- Rename a list. Its items should remain.
- Swipe an item to delete it. Confirm, and verify only that item disappears.
- Swipe a list to delete it. Cancel once to verify that nothing changes, then confirm on a disposable list.

## 4. Test iPhone Siri

1. Open array once after installing. Make sure the Business Ideas list exists.
2. Invoke Siri and say **“Capture with array.”**
3. When asked, say **“Add a neighborhood tool library to my list Business Ideas.”**
4. Expected: a spoken confirmation containing the complete captured text and **Business Ideas**, followed by one new item at the top of that list.
5. Repeat with **“Add a pop-up bookstore to my list business idea.”** The singular name should match Business Ideas.
6. Use **“Add milk to my list Groceries”** when Groceries does not exist. Expect failure and no changes; no destination clarification question.
7. Create **Business Idea A**, then say **“Add a test to my list business idea.”** That deliberately close pair should fail as ambiguous. Exact **Business Ideas** should still work.
8. Lock the phone and repeat a valid capture. Enable Siri while locked in Settings if you want this behavior. After restarting the phone, unlock it once before testing background capture.

If Siri does not discover array, open Shortcuts → Apps → array and run **Capture a Thought** with a typed full command first. This isolates action execution from speech recognition/routing. If the action is absent, relaunch array and check the build’s App Intents metadata warnings.

For an explicit user shortcut: create a shortcut containing array’s **Capture a Thought**, set **Capture command** to **Ask Each Time**, and name it **array capture**. Invoke that name with Siri. In shortcut details, enable **Show on Apple Watch** for Watch testing. Depending on the OS, Siri may already speak the action’s dialog. Only add a **Speak Text** action using the result if it does not; otherwise you may hear the confirmation twice.

If Siri displays instead of speaking confirmation, check Siri’s spoken-response settings. array returns a dialog; the operating system decides how to present it.

## 5. Install and test the Watch companion

1. Keep the iPhone unlocked nearby for the initial setup. In Xcode → Window → Devices and Simulators, wait for the paired Watch to become available. Enable Developer Mode on the Watch if prompted.
2. Choose scheme **GatherWatch**, select your physical Watch, and Run. The iPhone build also embeds the companion; if necessary check the iPhone’s Watch app under available apps to install it.
3. Open array on the iPhone and Watch once. Do not force-quit the phone app during normal capture testing.
4. On Watch, tap **Capture command**, use system dictation, and say “Add a neighborhood tool library to my list Business Ideas.” Tap **Save thought**.
5. Listen for the saved text and list name. Verify exactly one item appeared on the phone.
6. Next try Watch Siri: “Capture with array,” then the full command. If it does not route to the app, use the user shortcut above with Show on Apple Watch enabled.
7. Finally lock the iPhone, leave it in your pocket, and repeat from Watch Siri. **This is the main product acceptance gate.** Also test after the phone app has been backgrounded for several minutes.
8. Disconnect the phone temporarily. Watch capture must report a failure or uncertain result, never a false success. Independent/offline Watch operation is not implemented.

Watch app **Retry** uses the same request ID to prevent duplicate saves after a lost reply (for the latest 200 requests). Editing the command creates a new request. A fresh Siri invocation is also a new request: if confirmation is lost, check the phone before dictating again. The Watch’s typed/dictated command and retry state are currently in memory; leaving/restarting the Watch app may discard that pending state.

## 6. Run automated checks on the Mac

In Terminal, change into the unzipped Gather folder and run:

```sh
swift test
```

This executes the real Swift domain/storage tests: naming, CRUD/persistence, ordering, parsing, fuzzy ambiguity, retry deduplication, corruption protection, failed writes, and concurrent capture. It does not test SwiftUI, Siri, Watch transport, or Apple SDK compilation.

To compile the app without device signing:

```sh
xcodebuild -project Gather.xcodeproj -scheme Gather -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build
```

Install the iOS and watchOS simulator platforms first because the iPhone target embeds the Watch companion. Then follow the physical-device steps above; simulator success cannot prove Siri or locked-phone behavior.

## Keep your first test results small

Report: device/OS versions; the exact words spoken; what Siri repeated; whether the phone was locked; which list received the item; and the first error if any. Please test with disposable thoughts until the device gates pass.

Your data is in the iPhone app’s Application Support/Gather/lists.json. A regular rebuild with the same bundle ID should preserve it. Deleting the app or changing its bundle ID does not preserve access to that store. There is no app-level sync, export, or recovery UI in this MVP. Device backup behavior is controlled by your Apple settings.
