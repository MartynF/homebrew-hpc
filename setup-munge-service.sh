#!/bin/bash
# Sets up munge as a system-wide LaunchDaemon
# Must be run with sudo.

set -euo pipefail

if [[ "$(id -u)" -ne 0 ]]; then
  echo "error: must run with sudo: sudo $0" >&2
  exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SBIN_DIR="$(cd "${SCRIPT_DIR}/../../sbin" 2>/dev/null && pwd || true)"

if [[ -z "$SBIN_DIR" ]] || [[ ! -x "${SBIN_DIR}/munged" ]]; then
  MUNGED_BIN="$(command -v munged || true)"
  if [[ -z "$MUNGED_BIN" ]]; then
    echo "error: can't locate munged " >&2
    exit 1
  fi
  SBIN_DIR="$(cd "$(dirname "$MUNGED_BIN")" && pwd)"
fi
MUNGED_BIN="${SBIN_DIR}/munged"
MUNGEKEY_BIN="${SBIN_DIR}/mungekey"

USERNAME="_munge"
GROUPNAME="_munge"
PLIST_DST="/Library/LaunchDaemons/org.dun.munged.plist"

echo "==> Using munged: ${MUNGED_BIN}"

if dscl . -read "/Users/${USERNAME}" >/dev/null 2>&1; then
  echo "==> ${USERNAME} user already exists, skipping account creation"
else
  echo "==> Finding a free GID/UID"
  GID=300
  while dscl . -list /Groups PrimaryGroupID 2>/dev/null | awk '{print $2}' | grep -qx "$GID"; do
    GID=$((GID + 1))
  done
  UID_=$GID
  while dscl . -list /Users UniqueID 2>/dev/null | awk '{print $2}' | grep -qx "$UID_"; do
    UID_=$((UID_ + 1))
  done
  echo "==> Creating ${GROUPNAME} group (gid ${GID})"
  dscl . -create "/Groups/${GROUPNAME}"
  dscl . -create "/Groups/${GROUPNAME}" PrimaryGroupID "$GID"
  dscl . -create "/Groups/${GROUPNAME}" RealName "MUNGE service group"

  echo "==> Creating ${USERNAME} user (uid ${UID_})"
  dscl . -create "/Users/${USERNAME}"
  dscl . -create "/Users/${USERNAME}" UserShell /usr/bin/false
  dscl . -create "/Users/${USERNAME}" RealName "MUNGE Uid 'N' Gid Emporium"
  dscl . -create "/Users/${USERNAME}" UniqueID "$UID_"
  dscl . -create "/Users/${USERNAME}" PrimaryGroupID "$GID"
  dscl . -create "/Users/${USERNAME}" NFSHomeDirectory /var/lib/munge
  dscl . -create "/Users/${USERNAME}" IsHidden 1
fi

echo "==> Creating/fixing state directories"
mkdir -p /etc/munge /var/lib/munge /var/log/munge /var/run/munge
chown -R "${USERNAME}:${GROUPNAME}" /etc/munge /var/lib/munge /var/log/munge /var/run/munge
chmod 0700 /etc/munge /var/lib/munge /var/log/munge
chmod 0755 /var/run/munge

DEFAULT_SOCKET="$("$MUNGED_BIN" --help 2>&1 | awk -F'[][]' '/--socket=PATH/{print $2}')"
if [[ -n "$DEFAULT_SOCKET" ]]; then
  DEFAULT_SOCKET_DIR="$(dirname "$DEFAULT_SOCKET")"
  if [[ "$DEFAULT_SOCKET_DIR" != "/var/run/munge" ]]; then
    echo "==> Linking compiled-in default socket dir (${DEFAULT_SOCKET_DIR}) to /var/run/munge"
    KEG_VAR_DIR="$(dirname "$(dirname "$DEFAULT_SOCKET_DIR")")"
    KEG_OWNER="$(stat -f '%Su:%Sg' "$SBIN_DIR")"
    rm -rf "$DEFAULT_SOCKET_DIR"
    mkdir -p "$(dirname "$DEFAULT_SOCKET_DIR")"
    ln -sfn /var/run/munge "$DEFAULT_SOCKET_DIR"
    chown -R "$KEG_OWNER" "$KEG_VAR_DIR"
  fi
fi

if [[ -f /etc/munge/munge.key ]]; then
  echo "==> Key already exists, skipping generation"
else
  echo "==> Generating key as ${USERNAME}"
  sudo -u "${USERNAME}" "$MUNGEKEY_BIN" --keyfile=/etc/munge/munge.key --verbose
fi

echo "==> Installing LaunchDaemon: ${PLIST_DST}"
cat > "$PLIST_DST" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>Label</key>
	<string>org.dun.munged</string>
	<key>ProgramArguments</key>
	<array>
		<string>${MUNGED_BIN}</string>
		<string>--foreground</string>
		<string>--trusted-group=daemon</string>
		<string>--key-file=/etc/munge/munge.key</string>
		<string>--seed-file=/var/lib/munge/munged.seed</string>
		<string>--log-file=/var/log/munge/munged.log</string>
		<string>--pid-file=/var/run/munge/munged.pid</string>
		<string>--socket=/var/run/munge/munge.socket.2</string>
	</array>
	<key>UserName</key>
	<string>${USERNAME}</string>
	<key>GroupName</key>
	<string>${GROUPNAME}</string>
	<key>RunAtLoad</key>
	<true/>
	<key>KeepAlive</key>
	<true/>
	<key>StandardOutPath</key>
	<string>/var/log/munge/munged.log</string>
	<key>StandardErrorPath</key>
	<string>/var/log/munge/munged.log</string>
</dict>
</plist>
PLIST
chown root:wheel "$PLIST_DST"
chmod 644 "$PLIST_DST"

echo "==> (Re)loading service"
launchctl bootout system "$PLIST_DST" >/dev/null 2>&1 || true
launchctl bootstrap system "$PLIST_DST"

echo "==> Done. Check status with:"
echo "      sudo launchctl print system/org.dun.munged"
echo "    Test as any user with:"
echo "      munge -n | unmunge"
