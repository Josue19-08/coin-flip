#!/bin/sh
# Measures clean and incremental build times and prints a Markdown table.
# Usage: ios/scripts/measure-build.sh [runs]   (default 3 runs per measurement, median reported)
# Results depend on the machine: record the hardware next to the table.
set -eu
cd "$(dirname "$0")/.."
export PATH="/opt/homebrew/bin:$PATH"
RUNS="${1:-3}"
DEST="generic/platform=iOS Simulator"
DD="$(mktemp -d)/dd"

now() { perl -MTime::HiRes=time -e 'printf "%.2f\n", time'; }

# Median of the numbers given as arguments.
median() { printf '%s\n' "$@" | sort -n | awk '{a[NR]=$1} END {print a[int((NR+1)/2)]}'; }

# build_app: builds the app scheme into $DD.
build_app() {
    xcodebuild -quiet -project CoinFlip.xcodeproj -scheme CoinFlip -destination "$DEST" \
        -derivedDataPath "$DD" CODE_SIGNING_ALLOWED=NO build >/dev/null 2>&1
}

# build_pkg <dir> <scheme>: builds one local package.
build_pkg() {
    (cd "Packages/$1" && xcodebuild -quiet -scheme "$2" -destination "$DEST" \
        -derivedDataPath "$DD-pkg" CODE_SIGNING_ALLOWED=NO build >/dev/null 2>&1)
}

timed() { start=$(now); "$@"; end=$(now); echo "$end - $start" | bc; }

echo "| Build | Median (s) | Runs (s) |"
echo "|-------|-----------:|----------|"

row() { # row <label> <values...>
    label="$1"; shift
    echo "| $label | $(median "$@") | $* |"
}

# Clean builds, one package at a time (dependencies included).
for entry in "Core:Core" "DesignSystem:DesignSystem" "Networking:Networking" "AppSecurity:AppSecurity" "Features:Features-Package"; do
    dir="${entry%%:*}"; scheme="${entry##*:}"
    values=""
    for _ in $(seq "$RUNS"); do
        rm -rf "$DD-pkg"
        values="$values $(timed build_pkg "$dir" "$scheme")"
    done
    # shellcheck disable=SC2086
    row "Clean: $dir package" $values
done

# Clean build of the whole app.
values=""
for _ in $(seq "$RUNS"); do
    rm -rf "$DD"
    values="$values $(timed build_app)"
done
# shellcheck disable=SC2086
row "Clean: whole app" $values

# Incremental builds of the app: first warm the build, then change one file and rebuild.
rm -rf "$DD"; build_app

values=""
for _ in $(seq "$RUNS"); do values="$values $(timed build_app)"; done
# shellcheck disable=SC2086
row "Incremental: no change" $values

probe() { # probe <label> <file>: appends a comment, rebuilds, restores the file.
    label="$1"; file="$2"
    values=""
    for _ in $(seq "$RUNS"); do
        echo "// build-time probe $(now)" >> "$file"
        values="$values $(timed build_app)"
    done
    git checkout -q -- "$file"
    # shellcheck disable=SC2086
    row "Incremental: change in $label" $values
}

probe "Core" Packages/Core/Sources/Core/CoreInfo.swift
probe "DesignSystem" Packages/DesignSystem/Sources/DesignSystem/DesignSystemInfo.swift
probe "a feature (LoginFeature)" Packages/Features/Sources/LoginFeature/LoginFeatureInfo.swift
probe "the app target" CoinFlip/RootView.swift
build_app  # leave the tree and caches consistent
