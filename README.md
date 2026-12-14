# Signet iOS SDK

Device signals for Signet, and `presentVerification` for its hosted ID verification. Requires iOS 15 or later. MIT licence.
It never reads the advertising identifier (IDFA).

## Install

```swift
dependencies: [
    .package(url: "https://github.com/Signet-Sentry/signet-ios.git", from: "0.4.0")
]
```

In Xcode: File, Add Package Dependencies, and that address.

The package ships Apple's privacy manifest (`PrivacyInfo.xcprivacy`): no tracking; a device id, coarse location (the city, region and country the server derives from the IP address, never finer than a city) and device characteristics, linked to the person and used for app functionality (fraud prevention); and the two required-reason APIs it calls, UserDefaults (CA92.1) and a file timestamp (C617.1). Xcode adds it to your app's privacy report. The manifest covers the device signals only: `presentVerification` opens Signet's hosted ID verification page, which collects the document and the face; that is described in the privacy policy (https://signetsentry.com/privacy) and the ID verification guide (https://signetsentry.com/guide/verify), not in the manifest.

## Collect a device profile

Add `app:com.your.bundle` to your public site key's allowed origins (or leave the list empty).

```swift
import Signet

let signet = SignetClient(siteKey: "pk_live_...", appId: "com.your.bundle", timeout: 3)
let sessionId = try await signet.collect()
// Send sessionId to your server, which calls POST /v1/assess.
```

## ID verification

1. List your app's scheme (for example your bundle id in lower case) in your Verify settings (`app_schemes`).
2. On your server, create the verification with `return_url: "com.your.bundle://verified"` and give the app the `url` it returns.
3. In the app:

```swift
let id = try await presentVerification(url)
// Ask your server for the outcome: GET /v1/verifications/{id} or the webhook. Never decide in the app.
```

The returned id is only a hint, because any app can open your scheme. Check that it is the verification your server created for this
person. `presentVerification` throws `SignetVerificationError.cancelled` when the person closes the page.

`Examples/VerificationSample` runs a test verification end to end.

Guide: https://signetsentry.com/sdks
