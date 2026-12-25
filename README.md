# Signet iOS SDK

Collect a device profile in your iOS app and send the session id to your server, which calls `POST /v1/sessions/{sessionId}`. Show Signet's hosted
ID verification with `presentVerification`.

Requires iOS 15 or later. It never reads the advertising identifier (IDFA). It is a compiled framework, built and tested with Xcode 27.3. [License](LICENSE)

## Install

Swift Package Manager:

```swift
dependencies: [
    .package(url: "https://github.com/Signet-Sentry/signet-ios.git", from: "1.1.0")
]
```

In Xcode: File, Add Package Dependencies, and that address.

An app that used a version before 1.1.0 updates the package once: File, Packages, Update to Latest Package Versions.

## Collect a device profile

Add `app:com.your.bundle` to your public site key's allowed origins (or leave the list empty).

```swift
import Signet

let signet = SignetClient(siteKey: "pk_live_...", appId: "com.your.bundle", timeout: 3)
do {
    let sessionId = try await signet.collect()
    // Send sessionId to your server, which calls POST /v1/sessions/{sessionId}.
} catch {
    // Carry on with your flow; a short timeout means it never waits long.
}
```

Options:

- `useDurableId` (default `true`): keep a random device id in the Keychain. `resetDurableId()` deletes it: the next collects send a new
  id that Signet never carries over to the old device. It returns `false` when the Keychain could not keep the reset.
- `keychainAccessGroup`: share that id across your apps. Add Keychain Sharing with the same group to each target and pass the full
  group, for example `"ABCDE12345.com.your.shared"`.
- `allowLocation` (default `true`): when your app already has location permission, send the last position the device already has (no
  older than 15 minutes), so the answer's `proximity` can say which area it is in (an ID; Signet keeps no position). The SDK never asks
  for the permission or starts location updates. With the permission granted, iOS shows its location arrow for a moment while `collect()`
  runs. Because it is on by default, declare precise location in your App Store privacy
  details (linked to the user, app functionality) and make sure your location purpose string and App Review's rules cover fraud
  prevention; otherwise set `false` to read no location at all. (Before 1.1.1, `false` stopped the position, but while your app held the
  permission the last known location was still read, to tell whether it was simulated.)
- `useAppAttest` (default `false`): add Apple App Attest. Turn attestation on for your account too, in the dashboard, Products → Devices → Mobile app attestation.

Per-device flags need no option: once you add your Apple key in the dashboard (Products → Devices → Per-device flags), `collect()` also
sends Apple's DeviceCheck token for the session, and your server reads and sets the two flags Apple keeps for the device. Without the
key nothing extra is sent.

## Changes during a session

From a successful `collect()` until the next one starts, the SDK watches that session. When something that can change its answer
changes on the phone, such as a VPN going on, it posts an update for the session. It asks for no permission and needs no entitlement.

```swift
SignetClient.onChange { changed in
    // An update changed an answer of the session, named in `changed` (for example ["vpn"]). Ask your server to assess it again.
}
await SignetClient.stopWatching()   // for example when the person leaves the flow
```

The callback runs on the main queue, and only when an update changed an answer. It is given the keys of the `smart_signals` that
changed: never their values and not the verdict. `SignetClient.onChange { ... }` with no parameter still works. Your server reads the new
answer with `POST /v1/sessions/{sessionId}`, and a webhook endpoint that names `session.changed` in its events is told the same keys.

## Link the app and the browser on one phone

`webLink` makes a single-use value for the app's session and adds it to the URL you open in a browser, so Signet can tell that the
page and the app are one phone. The two visitors stay two; one is related to the other. Call it after `collect()`.

```swift
let page = await signet.webLink(URL(string: "https://shop.example.com/checkout")!)
UIApplication.shared.open(page)   // open it straight away: the value works once and lives two minutes
```

The value goes in the URL's fragment (`#sg_h=...`), which never reaches your server or its logs. A page that routes by its fragment calls
`webLink(url, query: true)`; `query: true` puts the value in your server's logs and in the Referer header, where anyone who reads them could use it once before your page redeems it; it is single use and expires quickly. When there is no session, the feature is off for your account, the limit is reached or anything fails, you get
`url` back unchanged. It asks for no permission and no entitlement.

The other way, from the browser to the app: the page calls `Signet.appLink()` for a value and adds it as `sg_h` to the universal link that opens
your app. In the app, pass the link you were opened with to `openedLink`. It returns the link without `sg_h`, and when there was one it runs a
fresh `collect()` carrying it, so the app and the browser are related the same way.

```swift
let link = await signet.openedLink(url)   // route on `link`; the session it started replaces the last one
```

## ID verification

1. On your server, create the verification with `return_url: "com.your.bundle://verified"` (your bundle id in lower case) and give the app
   the `url` it returns.
2. In the app:

```swift
let id = try await presentVerification(url)
// Ask your server for the outcome: GET /v1/verifications/{verificationId} or the webhook. Never decide in the app.
```

3. Before you use a live key, list the scheme in the dashboard: Identity, then Settings, "Your apps' URL schemes" (`app_schemes`). A test key
   takes any app scheme.

The returned id is only a hint, because any app can open your scheme. Check that it is the verification your server created for this
person. `presentVerification` throws `SignetVerificationError.cancelled` when the person closes the page. Pass `callbackScheme:` when
your scheme is not your bundle id.

`Examples/VerificationSample` runs a test verification end to end.

## Networking

The SDK sends its requests through a `URLSession` of its own. A `URLProtocol` class your app registers with `URLProtocol.registerClass`, for example to log or mock traffic, does not see them, and there is no hook to include one.

## What is collected

- A random device id kept on the device (see `useDurableId`), and `identifierForVendor`
- Only once you add your Apple key for per-device flags: Apple's DeviceCheck token
- Model, OS version, screen size, locale and timezone
- App security: whether the app, the phone and the phone's connection to Signet have been changed, where the app was installed from,
  and with `useAppAttest` an App Attest assertion
- State of the phone: settings of the phone and the app that matter for security, whether the screen is shared, whether a call is in
  progress (never who or what), whether a VPN or proxy is in use, battery and screen lock state, and how long ago the app was installed
- While a session is watched (see above), the same facts again when one of them changes
- Only if your app already has location permission, and unless `allowLocation` is `false`: whether the last known location was
  simulated, and that location with its accuracy and age, which Signet turns into an area ID and does not keep (the SDK never asks for
  permission)
- Never: IDFA, contacts, photos, or anything the person types

Mention the device id in your privacy notice: it can outlast a reinstall.

The package ships Apple's privacy manifest (`PrivacyInfo.xcprivacy`): no tracking; a device id, precise location (the last known location above, only with your app's permission), coarse location (the city, region and country the server derives from the IP address, never finer than a city) and device characteristics, linked to the person and used for app functionality (fraud prevention); and the two required-reason APIs it calls, UserDefaults (CA92.1) and a file timestamp (C617.1). Xcode adds it to your app's privacy report. The manifest covers the device signals only: `presentVerification` opens Signet's hosted ID verification page, which collects the document and the face; that is described in the privacy policy (https://signetsentry.com/privacy) and the ID verification guide (https://signetsentry.com/guide/verify), not in the manifest.

Guide: https://signetsentry.com/sdks
