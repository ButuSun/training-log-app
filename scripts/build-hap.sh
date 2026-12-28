#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
tool="${COMMANDLINE_TOOL_DIR:?Set to extracted command-line-tools directory}"
export DEVECO_SDK_HOME="$tool/sdk"
export OHOS_SDK_HOME="$tool/sdk/default/openharmony"
export PATH="$tool/bin:$tool/tool/node/bin:$tool/sdk/default/openharmony/toolchains:$PATH"
test -d "$DEVECO_SDK_HOME"
command -v hvigorw
command -v ohpm
hvigorw -v
ohpm -v
ohpm install
hvigorw assembleHap --mode module -p product=default -p module=entry@default -p buildMode=debug --no-daemon
mkdir -p artifacts
find entry/build -type f -name '*unsigned.hap' -exec cp {} artifacts/training-log-unsigned.hap \;
test -s artifacts/training-log-unsigned.hap
unzip -t artifacts/training-log-unsigned.hap
(cd artifacts && sha256sum training-log-unsigned.hap > SHA256SUMS)
