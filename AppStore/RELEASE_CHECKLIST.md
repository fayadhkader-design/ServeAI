# ServeAI Release Checklist

## Verified locally

- [x] Release configuration compiles for a generic iOS device.
- [x] Store-style bundle validation succeeds.
- [x] App Icon is compiled into the Release bundle.
- [x] Camera, microphone, and Photos permission descriptions are present.
- [x] A valid no-tracking/no-collection privacy manifest with `UserDefaults` (`CA92.1`) declaration is present at the app-bundle root.
- [x] The build declares no non-exempt encryption.
- [x] Evaluation-only model artifacts are excluded and guarded in Release.
- [x] Internal pilot-capture and coach-calibration tools are gated behind `#if DEBUG`.
- [x] Training/release pipeline regression tests pass.
- [x] Annotation portal regression tests pass.

## Device validation

- [ ] Grant the Apple Development private key to Apple signing tools.
- [ ] Run `PoseCalibrationIntegrationTests.testPoseCropCalibrationEvidence` on the connected iPhone.
- [ ] Preserve and inspect the JSON calibration attachment.
- [ ] Run the full native test suite on the physical iPhone.
- [ ] Perform manual camera, Photos import, processing, report, history, deletion, permissions, VoiceOver, Dynamic Type, and Reduce Motion smoke tests.

## App Store Connect

- [x] Confirm active paid Apple Developer Program membership and agreements.
- [x] Create the ServeAI app record using bundle ID `com.serveai.app`.
- [x] Verify the deployed privacy policy and support pages at the GitHub Pages HTTPS URLs recorded in `APP_STORE_COPY.md` (HTTP 200 with matching local content on August 7, 2026).
- [x] Replace every placeholder in the local policy/support copy without publishing private contact information.
- [x] Complete App Privacy as “Data Not Collected” only if the shipped build still has no transmission or third-party collection.
- [x] Complete age rating, content rights, category, DSA trader status, export-compliance, and availability questions.
- [x] Capture updated 6.9-inch iPhone screenshots from the redesigned UI (`AppStore/Screenshots/01–05`).
- [x] Archive, validate, and upload build `1.0 (4)` (superseding TestFlight build 3 from before the editorial redesign).
- [x] Add App Review contact details and the prepared review notes.
- [ ] Test through internal TestFlight before requesting external TestFlight or App Review.
- [x] Approved by Apple App Review and live on the App Store as Version 1.0 (Build 4) on December 5, 2026: https://apps.apple.com/us/app/serveai/id6795934334
- [x] Uploaded and submitted Version 1.0.1 (Build 5) to App Review on December 5, 2026 — approved and live on the App Store on December 6, 2026.
- [x] Uploaded and submitted Version 1.0.2 (Build 6) to App Review on December 6, 2026 (visual framing headroom guide, 1080p 60 fps in-app capture + angle/Slo-Mo tips, edge-specific out-of-frame diagnostics, per-phase & angle-filtered Progress trends).

## Model truthfulness gate

- [x] Release defaults to the on-device Vision heuristic.
- [x] Reports distinguish video evidence from model correctness.
- [x] Unvalidated models cannot claim production validation.
- [ ] A trained model must not replace the heuristic until the signed held-out-player, subgroup, repeatability, rights, and coach-ground-truth gates all pass.
