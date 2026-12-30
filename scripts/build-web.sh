#!/bin/bash
set -euo pipefail

base_href="${1:-/klit/app/}"
proxy="${2:-${KILT_WEB_PROXY:-}}"

args=(web --wasm --release --base-href "$base_href")
if [ -n "$proxy" ]; then
  args+=("--dart-define=KILT_WEB_PROXY=$proxy")
fi

flutter build "${args[@]}"
