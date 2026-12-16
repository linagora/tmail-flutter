#!/usr/bin/env bash
# Gives the fault gate a Drive token, so tests can delete Drive files through it.
# The token goes by stdin, never by argv or the log.
set -euo pipefail
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$here/drive-reset.sh"
drive_session
printf '%s' "$drive_token" | curl -q -s -f -X POST --noproxy '*' --data-binary @- \
  http://127.0.0.1:8099/__gate/drive/token > /dev/null
