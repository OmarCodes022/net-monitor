#!/bin/bash
# Collector: samples nettop every INTERVAL and appends per-process deltas as TSV.
# Columns: epoch  net_key  process  down_bytes  up_bytes
# net_key = default gateway IP, a stable per-network fingerprint that works
# automatically (SSID reads are unreliable for CLI tools on this machine, so
# we key on the router instead - no manual tagging needed, see README).
# Fully local (nettop/route read kernel state) - consumes no network data.
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DATA="${1:-$HERE/usage.tsv}"
INTERVAL="${2:-60}"
IFACE="${3:-en0}"

current_net() {
  route -n get default 2>/dev/null | awk '/gateway/{print $2; exit}'
}

while true; do
  now="$(date +%s)"
  net="$(current_net)"; [ -z "$net" ] && net="(offline)"
  nettop -P -n -x -l 2 -s "$INTERVAL" -J bytes_in,bytes_out 2>/dev/null \
    | awk -v ts="$now" -v net="$net" '
        /bytes_in/ {s++; next}
        { ob=$NF; ib=$(NF-1); nm=$0; sub(/[ \t]+[0-9]+[ \t]+[0-9]+[ \t]*$/,"",nm);
          if(s==1){i1[nm]=ib; o1[nm]=ob}
          else { di=ib-i1[nm]; du=ob-o1[nm]; if(di<0)di=0; if(du<0)du=0;
                 if(di>0||du>0) printf "%s\t%s\t%s\t%d\t%d\n", ts, net, nm, di, du } }
      ' >> "$DATA"
done
