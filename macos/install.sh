#!/bin/bash
set -eu
cd "$(dirname "$0")"
./build.sh
echo "TailRemote will quit. Existing permissions are left intact. macOS may ask again if the signature changes." >&2
app=$("$PWD/.build/TailRemote.app/Contents/Helpers/TailRemoteInstaller" --install)

cli_target="$app/Contents/MacOS/TailRemote"
if [[ -d /opt/homebrew/bin && -w /opt/homebrew/bin ]]; then
    ln -sf "$cli_target" /opt/homebrew/bin/tailremote
    printf 'Installed %s (CLI: /opt/homebrew/bin/tailremote)\n' "$app"
else
    mkdir -p "$HOME/.local/bin"
    ln -sf "$cli_target" "$HOME/.local/bin/tailremote"
    printf 'Installed %s (CLI: %s/.local/bin/tailremote)\n' "$app" "$HOME"
fi
