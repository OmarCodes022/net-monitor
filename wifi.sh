#!/bin/bash
# Shows the current network (gateway IP) and total data recorded per network.
# Attach a friendly name with: make label NAME="My Wifi"
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DATA="${DATA:-$HERE/usage.tsv}"
ALIASES="${ALIASES:-$HERE/networks.tsv}"

cur="$(route -n get default 2>/dev/null | awk '/gateway/{print $2; exit}')"
label="$(awk -F'\t' -v gw="$cur" '$1==gw{print $2; exit}' "$ALIASES" 2>/dev/null)"
if [ -n "$label" ]; then
  echo "  current network: $label ($cur)"
else
  echo "  current network: $cur (unlabeled - tag it with: make label NAME=\"...\")"
fi
[ -s "$DATA" ] || { echo "  (no usage data yet)"; exit 0; }

awk -F'\t' -v aliasfile="$ALIASES" '
  BEGIN{ while((getline line < aliasfile) > 0){ split(line,f,"\t"); if(f[1]!="") alias[f[1]]=f[2] } }
  function h(b,  u,i){ split("B KB MB GB TB",u," "); i=1; while(b>=1024 && i<5){b/=1024;i++} return sprintf("%.2f %s",b,u[i]); }
  { key=($2 in alias)?alias[$2]:$2; down[key]+=$4; up[key]+=$5 }
  END{
    printf "\n  %-30s %11s\n", "network", "total";
    printf "  %s\n", "-----------------------------------------";
    for(s in down) printf "  %-30s %11s\n", substr(s,1,30), h(down[s]+up[s]);
  }
' "$DATA"
