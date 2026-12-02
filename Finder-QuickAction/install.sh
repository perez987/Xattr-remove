#!/bin/bash
# Install the "Remove quarantine" Quick Action in ~/Library/Services
set -e
cd "$(dirname "$0")"
WF="Remove quarantine.workflow"
DEST="$HOME/Library/Services"
mkdir -p "$DEST"
rm -rf "$DEST/$WF"
cp -R "$WF" "$DEST/"
/usr/bin/xattr -dr com.apple.quarantine "$DEST/$WF" 2>/dev/null || true
/System/Library/CoreServices/pbs -flush 2>/dev/null || true
/System/Library/CoreServices/pbs -update 2>/dev/null || true
echo "Installed in: $DEST/$WF"
echo "If it does not appear in the contextual menu: System Settings > Keyboard > Keyboard Shortcuts > Services (enable it) and restart Finder (killall Finder)."
