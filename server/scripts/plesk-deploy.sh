#!/usr/bin/env bash
# Plesk post-deployment action (Git → tree.hvd.app → "Enable post deployment
# actions"):  bash server/scripts/plesk-deploy.sh
# Installs exactly what pnpm-lock.yaml says, builds the bundle (server/deploy/)
# and restarts the Node.js app through Passenger.
set -euo pipefail
cd "$(dirname "$0")/.." # server/

# Plesk's Node.js lives under /opt/plesk/node/<major>/bin; use the newest one.
for d in /opt/plesk/node/{25,24,23,22,21,20}/bin; do
  if [[ -x "$d/node" ]]; then
    export PATH="$d:$PATH"
    break
  fi
done
echo "node $(node -v) at $(command -v node)"

export CI=true # non-interactive pnpm
PNPM_VERSION="$(node -p "require('./package.json').packageManager.split('@')[1]")"
pnpm() { npx --yes "pnpm@$PNPM_VERSION" "$@"; }

pnpm install --frozen-lockfile
pnpm build

# Passenger restarts the app on the next request when tmp/restart.txt changes.
mkdir -p tmp
touch tmp/restart.txt
echo "deployed $(date '+%F %T')"
