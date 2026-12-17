#!/usr/bin/env bash
# Builds the Flutter web app and uploads it to the host by FTPS.
#
# Settings (in deploy.env at the repo root, which is git-ignored):
#   FTP_HOST=sgsv13.hostatom.com
#   FTP_USER=<your FTP user>
#   FTP_REMOTE_DIR=tree.hvd.app/public
# The password is read from the macOS Keychain. Add it once with:
#   security add-internet-password -s "$FTP_HOST" -a "$FTP_USER" -r "ftp " -w
# (it prompts for the password; nothing is written to disk in plain text).
# FTP_PASSWORD in the environment is used instead when set (e.g. CI).
set -euo pipefail
cd "$(dirname "$0")/.."

[[ -f deploy.env ]] && set -a && source deploy.env && set +a
: "${FTP_HOST:?set FTP_HOST in deploy.env}"
: "${FTP_USER:?set FTP_USER in deploy.env}"
FTP_REMOTE_DIR="${FTP_REMOTE_DIR:-tree.hvd.app/public}"

if [[ -z "${FTP_PASSWORD:-}" ]]; then
  FTP_PASSWORD="$(security find-internet-password -s "$FTP_HOST" -a "$FTP_USER" -w 2>/dev/null)" || {
    echo "No FTP password in the Keychain for $FTP_USER@$FTP_HOST. Add it with:" >&2
    echo "  security add-internet-password -s \"$FTP_HOST\" -a \"$FTP_USER\" -r \"ftp \" -w" >&2
    exit 1
  }
fi

echo "==> flutter build web ($(git rev-parse --short HEAD 2>/dev/null || echo no-git))"
flutter build web --release --base-href / --pwa-strategy=none

echo "==> uploading build/web to $FTP_HOST:/$FTP_REMOTE_DIR"
# The password goes to lftp on stdin, never on the command line (ps would show it).
lftp <<LFTP
set cmd:fail-exit yes
set ftp:ssl-force true
set ftp:ssl-protect-data true
set ssl:verify-certificate yes
set net:max-retries 3
set net:timeout 30
open -u "$FTP_USER","$FTP_PASSWORD" "$FTP_HOST"
mkdir -p -f "$FTP_REMOTE_DIR"
mirror --reverse --delete --parallel=4 --verbose=1 \
  --exclude-glob .htaccess --exclude-glob .well-known/ --exclude-glob .well-known \
  build/web "$FTP_REMOTE_DIR"
bye
LFTP
echo "==> done: https://tree.hvd.app"
