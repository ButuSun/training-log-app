# 2026-12-28
- Repository accessible with push permission; public visibility retained.
- Read current website index, training-history and daily-coach schemas. No source data copied into public repository.
- Added initial ArkTS data model and A/B defaults.
- Integrated native calendar, session editor, picker controls, persistent local preferences, read-only remote history and coach feed, Stage entry module and HarmonyOS project resources.
- CI targets official Huawei Cloud 5.1.0 Linux CLI (API 18); all toolchain ZIP downloads require the matching Huawei SHA-256 file. Minimum API is 12. This is a compatibility build, not an SDK 7-specific project.
- Model-only tests use Node's type stripping, not an ArkTS compiler.
- Need real Hvigor compile, package validation and legitimate device-bound debug signing before installation. No secret, UDID or certificate in this public repo. No cloud write integration; local changes are saved locally only.

## Verified build #1
- GitHub Actions run 52209901175: completed, success; source commit e5d9e794392b8bf619c4cebdd86f194d83bb9306.
- Retrieved artifact 18015807071; archive SHA-256 matched GitHub digest. Extracted HAP checked against SHA256SUMS and inspected ZIP: module.json, resources.index, ets/modules.abc, pack.info.
- Unsigned HAP is 123703 bytes, SHA-256 04dc85d4cb0a096f94ebfeb10f56ded61b4f22b180d450c3995ce4f8659c5fad; compiled on HarmonyOS 5.1.0.125, target API 18, minimum API 12. Bundle com.butusun.traininglog, debug version 0.1.0.
- User deliverable is unsigned, not ready for installation. Next: Huawei developer-account authorization and device UDID, trusted debug certificate/profile, sign and verify; then Mate X6 test. Do not publish signing keys or UDID.

## 2026-12-29
- Re-read current website, private history and coach feed; no source data changed.
- User has completed Huawei personal developer identity verification. Device registration, debug certificate and profile remain outstanding; no credentials collected.
- Commit 693fc1b8950b5fc048395e2585ce8b712dbacaf8 adds deletion confirmation and prevents overlapping refresh requests. New CI build requires verification; previous unsigned artifact remains available.
- Official signing overview: https://developer.huawei.com/consumer/cn/doc/app/agc-help-debug-overview-0000001955332054/ . Manual signing requires a registered device, debug certificate and profile. No signed package or hardware test yet.

## 2026-12-30
- Verified Dec 29 CI run 52426633131 succeeded, including official SDK checksum, HAP build and artifact upload. Artifact 18103829035 is unsigned; archive digest sha256:5867b9317824b9a7fe0d4cf93407ef7a133e8770463b5fbdfb7bf404653aa8d4.
- Re-read website, history schema and coach feed; no source writes. Commit bc81926fae42c9f3548da8f237e5114a06b7fd8f adds confirmation before leaving the workout editor and blocks header exit while saving. Confirmation is conservative even for unchanged drafts. System back gesture and device behavior remain untested.
- New CI status at check: [{"id":52652377167,"status":"queued","conclusion":null}].
- Debug certificate issuance reported by user; matching CER, private key custody, registered device and P7B still need verification. Repository is public: no signing materials or device identifiers may be committed. Official command-line signing: https://developer.huawei.com/consumer/cn/doc/HarmonyOS-Guides/ide-hmos-command-line-building-app/ . No signed HAP or device test yet.

## 2026-12-31
- Re-read website index, history and coach feed; no source writes.
- Dec 30 run 52652377167 completed successfully (SDK checksum, build, upload); unsigned artifact 18199612678, archive digest sha256:da6abf6c3d83061eb6d2115390e09901ba78d5cb8c703ad71bd60ddc3e8f4d33 (GitHub metadata, archive not independently downloaded today).
- Commit acf79867eff2fcde49f77a59a571effbae1edd26 centralizes header and system back handling; confirms leaving an unconfirmed exercise or session, consumes back while saving, preserves default calendar back. Conservative confirmation also applies to unchanged drafts. Source change verified; device gesture behavior not tested.
- New CI status: []. No new signed HAP. Next verify build and preserve plan metadata when editing existing records; device registration and matching signing materials still outstanding.

## 2027-01-01
- Verified the Dec 31 unsigned HAP build (run 52881281161, source commit acf79867eff2fcde49f77a59a571effbae1edd26).
- Completed developer-center debug certificate and device-specific provisioning. Signed the verified unsigned HAP locally, then verified the HAP digests, permission signature, embedded profile, bundle name, debug build mode and compiled ArkTS bytecode using the official OpenHarmony signing tool. Signed HAP delivered privately to the owner; actual physical-device installation and interaction remain unverified.
- Signing material and device-specific HAP are not committed or published. Keep the existing website and workout data unchanged.
- Owner confirmed physical Mate X6 installation at 15:23 Beijing time: HDC reported `install bundle successfully`. Launch, interaction, and foldable layout tests still await owner feedback. Reuse the existing authorized debug signing identity for updates.
- Owner requested matching the original monochrome website after first install. Commit 9e74b133efd0a2991320880c0dae9a3b2198a59a restores black/white palette, top controls, compact coach banner, cloud-completed calendar marks, pending local indicators, and monochrome icons. Version 0.1.1, versionCode 101; original app bundle, preferences, and save implementation retained. Build 53106826732 succeeded; artifact 18387934778 verified, signed locally with the same debug signing identity and verified via signing tool. Privately delivered update; physical upgrade and rendering await feedback.
- Cloud writing is not implemented in the native app. Existing website uses authenticated Worker GET /api/history and per-session PUT /api/session with readback. Website upload has a prior unresolved auth/Worker issue. Do not embed GitHub secrets or claim end-to-end sync before a real record is confirmed.

### Cloud-write acceptance gate (not implemented yet)
Use only synthetic local fixtures; never submit a fabricated workout to the live service.

```json
{"date":"2099-01-02","type":"A","planId":"fixture-plan","note":"base","exercises":[{"name":"fixture-movement","weight":6.25,"reps":8,"sets":3,"rpe":7,"note":"","planId":"fixture-plan","planItemId":"fixture-item","suggestedWeight":5}]}
```

Before enabling uploads:
- Edit only the repetition count to 9. Verify that 6.25 survives exactly and all unchanged session/exercise plan attribution survives the editor, persistence, app restart, serialization, and read-back. An intentionally replaced movement must not inherit incorrect attribution.
- Make a local note edit from the fixture base, then simulate a remote edit of the same date. Detect the changed base before PUT; retain both versions and require explicit resolution. A client-side comparison by itself is not an atomic concurrency guard; verify the server-side conditional update or equivalent.
- Simulate authentication failure, interrupted network, and HTTP success followed by mismatched read-back. Keep the original pending draft and its base across restart; never mark it synced until the authenticated read-back confirms its complete record. Only the matching verified draft may clear from the queue.
- Keep the old local preferences and existing browser queue intact. Use the existing authenticated server interface only after verifying the real browser upload path, and keep repository credentials server-side. Public-mirror equality is not evidence of device upload.

### 2027-01-01: Version 0.1.2, same-source WebView
- At the owner's explicit request for an identical website and app, source commit b035b5f472fcb95e8710e77fb5f6bb1bc67af783 switches to the existing website in ArkWeb, reusing all interface, forms, and sync behavior. DOM storage enabled; local app login state is separate from the browser. First launch requires network. Old native records remain available for viewing and explicit backup; no automatic merge or deletion.
- CI run 53119051897 succeeded, artifact 18393721178 verified and locally signed against the same debug identity; versionCode 102, same bundle, certificate/profile identical. Delivered privately; physical installation and restart/login persistence not yet verified.
- Current website-to-cloud upload is still being investigated. Do not infer a successful upload from package compilation, cloud history reads, or the public mirror. The original browser pending queue is untouched.

### Version 0.1.3, 2027-01-01
- The owner installed 0.1.2, confirmed its interface is like the original website, and requested removal of the old-data banner. Commit 8b84dec99c1ca44b8d74d845ea7269b8d5862bb5 hides only that banner and leaves old preferences and ArkWeb DOM storage intact. No old record was deleted. Build 53120735726 and artifact 18394595659 verified; privately signed with the same debug identity, versionCode 103. Delivered privately; upgrade not yet user-confirmed.
- Existing Worker credential repaired; actual browser upload and read-back verified. New App shares that auth and upload flow. Login is persisted in WebView localStorage; no forced relogin or storage clearing. App new-workout upload and cold-restart persistence remain device checks. Owner prefers foldable refinements in the shared website instead of repeatedly recompiling the wrapper.

### Version 0.1.4, 2027-01-01
- On the first trusted-origin page load, prompt for the cloud password if no saved login exists; if a credential is saved, wait for automatic sync and only repeat login on verified HTTP 401. Network/temporary server errors do not invalidate login. Cancel leaves the website usable. No embedded password, no credential logging, and no storage or dataset reset.
- Source dcc385834e3d8decfaaffeefcd49251af8068a7c; CI run 53121643471, artifact 18395140122. Seven simulated login conditions passed. Archive and inner file checksums verified; signed locally using the same identity; versionCode 104, versionName 0.1.4, signature and original certificate/profile verified. Signed HAP delivered privately. User device launch and persistence across a cold restart still need verification.
