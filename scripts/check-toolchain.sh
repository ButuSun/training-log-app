#!/usr/bin/env bash
set -euo pipefail
if [[ -n "${COMMANDLINE_TOOL_DIR:-}" ]]; then
  export PATH="$COMMANDLINE_TOOL_DIR/bin:$COMMANDLINE_TOOL_DIR/node/bin:$COMMANDLINE_TOOL_DIR/hvigor/bin:$COMMANDLINE_TOOL_DIR/ohpm/bin:$PATH"
  export DEVECO_SDK_HOME="${DEVECO_SDK_HOME:-$COMMANDLINE_TOOL_DIR/sdk}"
fi
for tool in java node hvigorw ohpm; do
  command -v "$tool" >/dev/null || { echo "Missing: $tool" >&2; exit 1; }
done
java -version
node -v
hvigorw -v
ohpm -v
test -d "${DEVECO_SDK_HOME:?Set DEVECO_SDK_HOME}"
echo "Toolchain preflight passed; this is not a build."

