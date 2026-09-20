#!/bin/bash
# Removes the munge LaunchDaemon. Pass --purge to also remove the _munge
# account and all state directories (including the key).

set -euo pipefail

if [[ "$(id -u)" -ne 0 ]]; then
  echo "error: must run with sudo: sudo $0 [--purge]" >&2
  exit 1
fi

PURGE=0
if [[ "${1:-}" == "--purge" ]]; then
  PURGE=1
fi

USERNAME="_munge"
GROUPNAME="_munge"
PLIST_DST="/Library/LaunchDaemons/org.dun.munged.plist"

if [[ -f "$PLIST_DST" ]]; then
  echo "==> Stopping and unloading service"
  launchctl bootout system "$PLIST_DST" >/dev/null 2>&1 || true
  echo "==> Removing $PLIST_DST"
  rm -f "$PLIST_DST"
else
  echo "==> $PLIST_DST not present, skipping"
fi

if [[ "$PURGE" -eq 0 ]]; then
  echo "==> Done. Left ${USERNAME} account and state directories in place."
  echo "    Re-run with --purge to remove those too."
  exit 0
fi

echo "==> Purging state directories (including the key)"
rm -rf /etc/munge /var/lib/munge /var/log/munge /var/run/munge

if dscl . -read "/Users/${USERNAME}" >/dev/null 2>&1; then
  echo "==> Removing ${USERNAME} user"
  dscl . -delete "/Users/${USERNAME}"
fi
if dscl . -read "/Groups/${GROUPNAME}" >/dev/null 2>&1; then
  echo "==> Removing ${GROUPNAME} group"
  dscl . -delete "/Groups/${GROUPNAME}"
fi

echo "==> Done. Fully purged."
