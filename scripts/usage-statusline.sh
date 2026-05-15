#!/usr/bin/env bash
# Statusline helper for ClaudeUsageBar.
# Reads the JSON payload Claude Code pipes to its statusline, snapshots
# it to ~/.claude/usage-snapshot.json (atomic), and prints a short
# status string for Claude Code's own statusline display.
set -eu

SNAP="$HOME/.claude/usage-snapshot.json"
TMP="$SNAP.tmp.$$"

# Tee stdin to the snapshot file and a temp var for status formatting.
payload="$(cat)"
printf '%s' "$payload" > "$TMP"
mv -f "$TMP" "$SNAP"

# Emit a compact one-line status for the user (visible inside Claude Code).
echo "$payload" | python3 -c '
import json, sys
try:
    d = json.load(sys.stdin)
    rl = d.get("rate_limits", {}) or {}
    fh = rl.get("five_hour", {}).get("used_percentage")
    sd = rl.get("seven_day", {}).get("used_percentage")
    parts = []
    if fh is not None: parts.append(f"5h:{fh}%")
    if sd is not None: parts.append(f"7d:{sd}%")
    cw = d.get("context_window", {}).get("used_percentage")
    if cw is not None: parts.append(f"ctx:{cw}%")
    print(" · ".join(parts) if parts else "claude")
except Exception:
    print("claude")
'
