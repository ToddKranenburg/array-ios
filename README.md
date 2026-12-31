# array

Native, local-first voice capture and list management for iPhone, with an Apple Watch companion.

The application display name is **array**. Internal Xcode names remain `Gather` and `GatherWatch` for compatibility with the initial project.

## Development and device testing

- iOS 17+ and watchOS 10+
- iPhone bundle ID: `com.toddkranenburg.array`
- Watch bundle ID: `com.toddkranenburg.array.watchkitapp`
- Siri: “Capture with array.” When prompted, say a full command such as “Add a neighborhood tool library to my list Business Ideas.”

The first-generation project has passed structural validation but has not yet been compiled on Apple's SDKs. `START_HERE.md` contains the physical-device acceptance tests. `ARCHITECTURE.md` explains implementation choices and limitations.

## Cloud builds with Codemagic

1. Add this private GitHub repository to Codemagic. Choose the YAML configuration option.
2. Run **array — compile and test** first. This checks the real Swift core tests and builds both app targets without signing.
3. In Apple's developer portal, create explicit App IDs for the phone and companion bundle IDs above. Create the iOS app record in App Store Connect, and a TestFlight internal group named `Internal testers`.
4. In Codemagic, configure an App Store Connect API integration named `array-app-store-connect`. Set up an Apple Distribution certificate and App Store provisioning profiles for BOTH bundle identifiers. Keep credentials private and upload directly to Codemagic — never commit them.
5. Run **array — TestFlight internal**. The signed workflow increments the build number and uploads the app for internal TestFlight testing only; it does not submit the app for public App Store review.
6. Install from TestFlight on your iPhone. Install the companion on a paired Watch, if available.

Both workflows are manual until the first signed build succeeds; this avoids repeated unexpected use of cloud build minutes. The build number and bundle identifiers must remain stable/increasing as appropriate across later iterations.
