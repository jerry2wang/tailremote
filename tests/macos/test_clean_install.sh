#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
swiftc -DTAILREMOTE_INSTALLER macos/Sources/TailRemote/UpdaterTypes.swift \
  macos/Packaging/Installer.swift tests/macos/CleanInstallTests.swift -o "$work/test"
"$work/test"
