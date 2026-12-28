# 2026-12-28
- Repository accessible with push permission; public visibility retained.
- Read current website index, training-history and daily-coach schemas. No source data copied into public repository.
- Added initial ArkTS data model and A/B defaults.
- Integrated native calendar, session editor, picker controls, persistent local preferences, read-only remote history and coach feed, Stage entry module and HarmonyOS project resources.
- CI targets official Huawei Cloud 5.1.0 Linux CLI (API 18); all toolchain ZIP downloads require the matching Huawei SHA-256 file. Minimum API is 12. This is a compatibility build, not an SDK 7-specific project.
- Model-only tests use Node's type stripping, not an ArkTS compiler.
- Need real Hvigor compile, package validation and legitimate device-bound debug signing before installation. No secret, UDID or certificate in this public repo. No cloud write integration; local changes are saved locally only.
