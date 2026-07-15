#!/bin/zsh
set -euo pipefail
cd "${0:A:h}/.."
xcodegen generate
xcodebuild -project QuickShelf.xcodeproj -scheme QuickShelf \
  -destination 'platform=macOS' test CODE_SIGNING_ALLOWED=NO
