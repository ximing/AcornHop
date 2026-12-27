#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

if [[ -n "${HARMONY_CLI_HOME:-}" ]]; then
  cli="$HARMONY_CLI_HOME"
elif [[ -d "$HOME/harmony-cli-6/command-line-tools" ]]; then
  cli="$HOME/harmony-cli-6/command-line-tools"
elif [[ -d "/Applications/DevEco-Studio.app/Contents" ]]; then
  cli="/Applications/DevEco-Studio.app/Contents"
else
  echo "Error: HarmonyOS CLI or DevEco Studio not found. Set HARMONY_CLI_HOME or DEVECO_HOME." >&2
  exit 1
fi

export DEVECO_SDK_HOME="${DEVECO_SDK_HOME:-$cli/sdk}"

if [[ -z "${JAVA_HOME:-}" ]]; then
  if [[ -d "$cli/jbr/Contents/Home" ]]; then
    export JAVA_HOME="$cli/jbr/Contents/Home"
  elif [[ -d "$HOME/Library/Java/JavaVirtualMachines/amazon-corretto-21.jdk/Contents/Home" ]]; then
    export JAVA_HOME="$HOME/Library/Java/JavaVirtualMachines/amazon-corretto-21.jdk/Contents/Home"
  elif [[ -d "/Library/Java/JavaVirtualMachines/jdk-17.jdk/Contents/Home" ]]; then
    export JAVA_HOME="/Library/Java/JavaVirtualMachines/jdk-17.jdk/Contents/Home"
  fi
fi

if [[ -d "$cli/bin" ]]; then
  export PATH="$cli/bin:$PATH"
fi
if [[ -d "$cli/tools/node/bin" ]]; then
  export PATH="$cli/tools/node/bin:$cli/tools/ohpm/bin:$PATH"
fi
if [[ -n "${JAVA_HOME:-}" ]]; then
  export PATH="$JAVA_HOME/bin:$PATH"
fi

hvigorw_bin="${HVIGORW:-}"
if [[ -z "$hvigorw_bin" ]]; then
  if [[ -x "$cli/bin/hvigorw" ]]; then
    hvigorw_bin="$cli/bin/hvigorw"
  else
    hvigorw_bin="$cli/tools/hvigor/bin/hvigorw"
  fi
fi

exec "$hvigorw_bin" --mode module \
  -p product=default \
  -p module=entry@default \
  -p "buildMode=${BUILD_MODE:-debug}" \
  assembleHap --no-daemon "$@"
