#!/bin/bash
# Uninstall the "Remove quarantine" quick action
WF="$HOME/Library/Services/Remove quarantine.workflow"
rm -rf "$WF"
/System/Library/CoreServices/pbs -flush 2>/dev/null || true
echo "Removed: $WF"
