# Training Log — HarmonyOS
Native ArkTS/ArkUI personal workout journal. Current prototype: calendar, per-date exercise editor, local persistence, A/B plan, read-only website training history and daily coach feed. Local edits override the displayed cloud version for that date but are never uploaded. No personal history or secrets embedded.

## Build
Use verified official HarmonyOS 5.1.0 Command Line Tools (API 18). GitHub Actions downloads the pinned Huawei Cloud distribution and checks its published SHA-256, then runs the build. Locally run `COMMANDLINE_TOOL_DIR=/path/to/command-line-tools bash scripts/build-hap.sh`. The workflow produces an **unsigned** HAP only; do not install it as a signed app.

## Real device
Private signing requires a Huawei developer debug certificate, matching profile with registered device UDID, and securely held private key. Do not put these into this public repository. Debug installation via hdc requires a trusted device connection and developer mode. Build and hardware compatibility still need validation.

## Model test
Node 22.6+ with type stripping: `bash tests/model-test.sh`. This does not validate ArkUI or compile a HAP.
