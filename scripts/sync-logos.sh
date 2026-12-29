#!/bin/bash
set -euo pipefail

# 保留旧入口，所有平台共用一套生成流程。
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
exec bash "${ROOT_DIR}/assets/generate-icon.sh" "$@"
