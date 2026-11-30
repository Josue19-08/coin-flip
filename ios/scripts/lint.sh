#!/bin/sh
# Lints the iOS code: SwiftLint (rules) and swift-format (formatting).
# Usage: ios/scripts/lint.sh [--fix]
set -eu
cd "$(dirname "$0")/.."
export PATH="/opt/homebrew/bin:$PATH"

if [ "${1:-}" = "--fix" ]; then
    swift format --in-place --recursive CoinFlip CoinFlipTests Packages
    swiftlint --fix --quiet
fi

swift format lint --strict --recursive CoinFlip CoinFlipTests Packages
swiftlint --quiet
echo "Lint passed."
