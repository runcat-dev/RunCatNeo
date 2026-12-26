# 0001: Request the declared age range only where the system requires it

- Status: Accepted
- Date: 2026-12-26

## Context

California's Digital Age Assurance Act (AB 1043) takes effect on January 1, 2027 and requires apps to request an age signal from the operating system or the app store.
Apple provides the signal through the `DeclaredAgeRange` framework.

RunCat Neo has no feature that depends on age, so it only needs to request the signal.
Users outside the regulated regions should not see an age prompt from a menu bar app that shows system load.

The framework offers these relevant calls.

| Call | Availability | Purpose |
| --- | --- | --- |
| `isEligibleForAgeFeatures` | macOS 26.2 | Whether age-related obligations apply to the user |
| `requiredRegulatoryFeatures` | macOS 26.4 | Which features the regulations require, such as `declaredAgeRangeRequired` |
| `AgeRangeService.requestAgeRange(ageGates:_:_:in:)` | macOS 26.0 | Requests the age range and may show a prompt in an `NSWindow` |
| `EnvironmentValues.requestAgeRange` | macOS 26.0 | The same request for SwiftUI, without passing a window |

Apple documents that `isEligibleForAgeFeatures` returns `false` on macOS.
Both forms of `requestAgeRange` work regardless of that value.

## Options

### When to request

- **A. Always request on launch.**
  It does not depend on the region check, but every user in the world sees the prompt.
- **B. Check only `requiredRegulatoryFeatures`.**
  It does not depend on `isEligibleForAgeFeatures`, but it could show the prompt on a system that reports the user as not eligible.
- **C. Check `isEligibleForAgeFeatures`, then `requiredRegulatoryFeatures` (chosen).**
  Nothing changes for users today, and the request starts without an app update once macOS reports both.
  If macOS never reports the user as eligible, the request is never made, even in California.

### How to avoid asking again

- **A. Store a flag in `UserDefaults` after the first request.**
  The first implementation did this, because the documentation does not say whether the prompt appears again after the user declines.
- **B. Rely on the system (chosen).**
  Request on every launch and let the system decide whether to show the prompt.

### How to present the prompt

- **A. Pass the window of the status bar item to `AgeRangeService.requestAgeRange(ageGates:_:_:in:)`.**
  The first implementation did this.
  It works, but the view has to hand an `NSWindow` to the store.
- **B. Call `EnvironmentValues.requestAgeRange` from the menu bar label (chosen).**
  SwiftUI finds the window, and the view passes the action to the store in the same way as `openWindow`.
  The documentation does not say which window is used when the app has no regular window, so this was tested.

## Verification

Checked on macOS 27.2.1 in Japan with an adult Apple Account, using development-signed builds that had the entitlement and requested the age range without the region checks.
The relaunch results below were measured with option A.
Declining was tested with a similar resident menu bar app, because an app that has been shared with cannot be reset.

| State | Prompt on relaunch | Response |
| --- | --- | --- |
| Shared | No | `sharing`, in 0.02 seconds |
| Declined | No, in two relaunches | `declinedSharing`, in 0.13 seconds |
| "Share with Apps" set to Never after sharing | No, in two launches | `declinedSharing`, in about 0.7 seconds |

- With option A, the prompt appeared below the status bar item.
- With option B, called from a `MenuBarExtra` label while the status bar window was the only window, the prompt also appeared below the item, and `declinedSharing` was returned after declining.
  Its top edge overlapped the menu bar slightly, but nothing was cut off.
  This was tested with the similar menu bar app only, and only with the prompt that follows the first-time introduction.
- `isEligibleForAgeFeatures` returned `false`, and `requiredRegulatoryFeatures` did not contain `declaredAgeRangeRequired`.
- "Ask First", the default setting, asks once per app, not on every request.
- System Settings lists the apps that requested the age range.
  A declined app has a "Share Age Range Again" button, which lets the app request again.
  A shared app has no such button, and setting "Share with Apps" to Never and back to "Ask First" restores the shared state.

## Decision

- On launch, request the age range only when `isEligibleForAgeFeatures` is `true` and `requiredRegulatoryFeatures` contains `declaredAgeRangeRequired`.
- Request through `EnvironmentValues.requestAgeRange` from the menu bar label.
- Let `AgeRangeServiceClient` return a `Bool` for the required feature, as an exception to the rule that a client returns the raw result of the API.
  `RegulatoryFeature` is only available on macOS 26.4 and later, and a stored property cannot have a type that is newer than the deployment target, macOS 26.0.
  Returning the raw set would need type erasure or a mirrored type, which is more complex than the one-line membership check it would move.
  For the same reason, the client returns `false` on versions of macOS that do not have the API.
  When the deployment target reaches macOS 26.4, return the raw set and move the check to `AgeAssuranceService`.
- Do not store whether the request was made.
  A flag would duplicate what the system remembers, and it would make "Share Age Range Again" do nothing.
- Use the age gates 13, 16, and 18, which match the age brackets of the act.
- Discard the response.
  The app neither stores nor sends it, and no feature is limited by age.
- Log an error and continue when a check or the request fails.
- Treat the direct distribution build in the same way as the App Store build.
  The same app should not behave differently depending on where it was downloaded, and the act does not appear to be limited to apps from a store.
  California Civil Code [section 1798.500(c)](https://california.public.law/codes/civil_code_section_1798.500) defines an application by the devices it runs on, not by how it is distributed, and [section 1798.501(b)(1)](https://california.public.law/codes/civil_code_section_1798.501) requires a developer to request the signal from the operating system provider or a store.
  This is our reading of a third-party copy of the code, not legal advice or a settled interpretation.
  The `com.apple.developer.declared-age-range` entitlement needs a provisioning profile, so the release workflow signs this build with the Developer ID profile `runcatneo_devid`.
- Add the entitlement only to Release builds, in `RunCatNeoRelease.entitlements`, so that Debug builds and tests do not need an Apple Account.

## Consequences

- The behavior in California is not verified.
  Check by July 1, 2027 whether macOS returns `true` for `isEligibleForAgeFeatures` there, and reconsider the condition if it does not.
- The act was amended by AB 1856 in September 2026, and the text we read may not include the amendment.
  Check the amended text, including whether it changes the definition of an application or the duty of developers.
- The age range prompt has not been tested in the direct distribution build.
  The results above come from development-signed builds.
- macOS may refuse to launch the direct distribution build if its profile does not match the certificate, the bundle identifier, or the entitlements.
  Recreate `runcatneo_devid` and update the `DEVELOPER_ID_PROVISIONING_PROFILE_BASE64` secret when the Developer ID certificate or the capabilities of the App ID change, or before the profile expires.
- Closing the first-time introduction with "Not Now" was not tested, so the prompt may appear again on the next launch in that case.
- The prompt cannot be tested with a Debug build as it is.
  Sign it with `RunCatNeoRelease.entitlements` and skip the region checks temporarily.
  Each app can go through the first prompt only once per Apple Account, as far as testing showed.
