#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/pangwen-test.XXXXXXXX")"
python3 Tests/fixture.py "$tmp/case"
xcrun swiftc -module-cache-path "${MODULE_CACHE:-$tmp/Modules}" Sources/Context.swift Sources/Sync.swift Sources/Visual.swift Sources/Astra.swift Sources/Conversations.swift Tests/Core.swift -o "$tmp/test"
"$tmp/test" "$tmp/case"
if [[ "${1:-}" == "--ui" ]]; then
  python3 Tests/fixture.py "$tmp/ui"
  QA_BUILD=1 MODULE_CACHE="${MODULE_CACHE:-$tmp/Modules}" ./build.sh "$tmp"
  PANGWEN_TEST="$tmp/ui" "$tmp/PangwenTest.app/Contents/MacOS/Pangwen"
  echo "Test snapshots: $tmp/ui"
fi
