#!/bin/bash
# Attach a friendly name to a network fingerprint (gateway IP), once.
# Usage: label.sh <gateway-ip> <friendly name>
#   label.sh --current "My Home Wifi"   # label whatever network you're on right now
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ALIASES="${ALIASES:-$HERE/networks.tsv}"

if [ "${1:-}" = "--current" ]; then
  gw="$(route -n get default 2>/dev/null | awk '/gateway/{print $2; exit}')"
  name="${2:-}"
else
  gw="${1:-}"
  name="${2:-}"
fi

if [ -z "$gw" ] || [ -z "$name" ]; then
  echo "usage: label.sh <gateway-ip> <friendly name>"
  echo "       label.sh --current \"friendly name\""
  exit 1
fi

touch "$ALIASES"
grep -v "^${gw}	" "$ALIASES" > "$ALIASES.tmp" 2>/dev/null || true
printf '%s\t%s\n' "$gw" "$name" >> "$ALIASES.tmp"
mv "$ALIASES.tmp" "$ALIASES"
echo "labeled $gw as \"$name\""
