#!/usr/bin/env bash
# Installs a daily job that caps Docker's build cache and warns when the disk passes 80%.
# The build cache of another project on this server once filled the disk and took the sites down.
# For an email alert, put a healthchecks.io ping URL (never commit it) in /etc/disk-guard.url.
set -euo pipefail

cat > /etc/cron.daily/disk-guard <<'JOB'
#!/bin/sh
docker builder prune -af --max-used-space 5GB >/dev/null 2>&1 \
  || docker builder prune -af --filter until=168h >/dev/null 2>&1 \
  || logger -t disk-guard "build cache prune failed"

used=$(df --output=pcent / | tail -1 | tr -dc '0-9')
state=""
if [ "$used" -ge 80 ]; then
  state="/fail"
  logger -p user.warning -t disk-guard "disk ${used}% full"
fi
if [ -s /etc/disk-guard.url ]; then
  curl -fsS -m 10 --retry 3 --data "disk ${used}% used" "$(cat /etc/disk-guard.url)$state" >/dev/null || true
fi
echo "disk ${used}% used"
JOB
chmod 755 /etc/cron.daily/disk-guard
/etc/cron.daily/disk-guard
