#!/bin/bash
# Report: "what did I spend my data on in the last X", from usage.tsv.
# Usage:  report.sh [SINCE] [NET]
#   SINCE  30s | 45m | 2h | 3d | today   (default 1h)
#   NET    only count this network - a gateway IP, or a friendly name set via
#          label.sh (default: all networks)
# Env overrides: DATA, ALIASES, SINCE, NET  (positional args win).
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DATA="${DATA:-$HERE/usage.tsv}"
ALIASES="${ALIASES:-$HERE/networks.tsv}"
SINCE="${1:-${SINCE:-1h}}"
NET="${2:-${NET:-}}"

if [ ! -s "$DATA" ]; then echo "no data yet in $DATA - let the collector run a minute"; exit 0; fi
touch "$ALIASES"

now="$(date +%s)"
if [ "$SINCE" = "today" ]; then
  cutoff="$(date -v0H -v0M -v0S +%s)"
else
  n="${SINCE%[smhd]}"; unit="${SINCE##*[0-9]}"
  case "$unit" in
    s) cutoff=$((now - n));;
    m) cutoff=$((now - n*60));;
    h) cutoff=$((now - n*3600));;
    d) cutoff=$((now - n*86400));;
    *) cutoff=$((now - SINCE));;
  esac
fi

awk -F'\t' -v cutoff="$cutoff" -v now="$now" -v filt="$NET" -v since="$SINCE" -v aliasfile="$ALIASES" '
  BEGIN{
    while((getline line < aliasfile) > 0){
      split(line,f,"\t"); if(f[1]!="") alias[f[1]]=f[2];
    }
  }
  function netname(k){ return (k in alias) ? alias[k] : k; }
  function friendly(n){
    sub(/\.[0-9]+$/,"",n);           # drop trailing .PID
    if(n ~ /^[0-9]+\.[0-9]+/)        return "Claude Code";
    if(n=="codex")                   return "Codex CLI";
    if(n ~ /^Google Chrome/)         return "Google Chrome";
    if(n ~ /ChatGPT/)                return "ChatGPT Atlas";
    if(n ~ /Code Helper|Electron/)   return "VS Code";
    if(n ~ /[Ss]lack/)               return "Slack";
    if(n ~ /[Tt]ailscale/)           return "Tailscale";
    if(n=="mDNSResponder")           return "System DNS/Bonjour";
    if(n ~ /backupd|apsd|nsurlsessiond|cloudd|bird/) return "macOS (iCloud/system)";
    return n;
  }
  function h(b,  u,i){ split("B KB MB GB TB",u," "); i=1; while(b>=1024 && i<5){b/=1024;i++} return sprintf("%.2f %s",b,u[i]); }
  $1>=cutoff{
    disp = netname($2);
    if(filt!="" && tolower(disp)!=tolower(filt) && tolower($2)!=tolower(filt)) next;
    a=friendly($3); down[a]+=$4; up[a]+=$5; TD+=$4; TU+=$5;
    if(mint==0||$1<mint)mint=$1; if($1>maxt)maxt=$1; rows++;
    nets[disp]=1;
  }
  END{
    if(rows==0){ print "\n  no traffic recorded in the last " since (filt==""?"":" on " filt) "\n"; exit }
    cnt=0; for(a in down) apps[cnt++]=a;
    for(i=0;i<cnt;i++){ mx=i; for(j=i+1;j<cnt;j++) if(down[apps[j]]+up[apps[j]] > down[apps[mx]]+up[apps[mx]]) mx=j;
                        t=apps[i]; apps[i]=apps[mx]; apps[mx]=t; }
    scope = (filt=="" ? "all networks" : filt);
    span_txt = (since=="today" ? "today" : "in the last " since);
    printf "\n  Data usage %s  (network: %s)\n", span_txt, scope;
    printf "  %s\n", "------------------------------------------------------------";
    printf "  %-24s %11s   %9s %9s\n", "app", "total", "down", "up";
    printf "  %s\n", "------------------------------------------------------------";
    for(i=0;i<cnt;i++){ a=apps[i]; tot=down[a]+up[a];
      printf "  %-24s %11s   %9s %9s\n", substr(a,1,24), h(tot), h(down[a]), h(up[a]); }
    printf "  %s\n", "------------------------------------------------------------";
    printf "  %-24s %11s   %9s %9s\n", "TOTAL", h(TD+TU), h(TD), h(TU);
    span=maxt-mint; if(span<60)span=60;
    printf "  window: %d min of samples", int(span/60)+1;
    if(filt==""){ k=0; for(x in nets)k++; printf "  ·  %d network(s) seen", k }
    printf "\n\n";
  }
' "$DATA"
