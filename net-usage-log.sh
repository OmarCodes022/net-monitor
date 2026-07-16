#!/bin/bash
# Logs per-process wifi usage over intervals so you can spot data hogs.
# Each block: timestamp header, then top talkers with bytes moved that interval.
# Runs fully locally (nettop reads kernel counters) - uses no network data.
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LOG="${1:-$HERE/net-usage.log}"
INTERVAL="${2:-60}"   # seconds per sample window

echo "logging every ${INTERVAL}s to $LOG (kill this process to stop)"
while true; do
  ts="$(date '+%Y-%m-%d %H:%M:%S')"
  echo "== $ts (window ${INTERVAL}s) ==" >> "$LOG"
  nettop -P -n -x -l 2 -s "$INTERVAL" -J bytes_in,bytes_out 2>/dev/null | awk '
    /bytes_in/ {s++; next}
    { ob=$NF; ib=$(NF-1); nm=$0; sub(/[ \t]+[0-9]+[ \t]+[0-9]+[ \t]*$/,"",nm);
      if(s==1){i1[nm]=ib; o1[nm]=ob}
      else {di=ib-i1[nm]; do_=ob-o1[nm]; if(di>0||do_>0) printf "%-30s down=%9d  up=%9d\n", nm, di, do_} }
  ' | sort -k2 -t= -n -r | head -12 >> "$LOG"
done
