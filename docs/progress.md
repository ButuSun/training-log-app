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
