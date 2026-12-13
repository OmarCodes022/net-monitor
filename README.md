# net-monitor

**Find out exactly which apps are eating your data, per network, on macOS.**

<!-- screenshot: make report output -->
<!-- ![make report](docs/report.png) -->

A local, per-process Wi-Fi usage tracker for macOS. It answers one question:
**"what did I spend my data on, in the last X, on which network"**, with zero
manual bookkeeping once it's running.

Useful on a metered connection (mobile hotspot, capped plan) where you want
to know which processes are actually consuming data, broken down per app and
per network, without installing anything beyond what macOS ships with.

## What it does

- Samples per-process network usage every 60 seconds via `nettop`.
- Tags every sample with the network it happened on (see [How networks are
  identified](#how-networks-are-identified) for why this isn't the Wi-Fi
  name).
- Runs continuously in the background via `launchd`, survives reboots, starts
  at login.
- Consumes **zero network data itself** - `nettop` reads kernel counters
  locally; verified with `lsof` that it opens no sockets.
- Gives you a clean report, filterable by time window and by network, on
  demand.

## Quick start

```sh
git clone https://github.com/OmarCodes022/net-monitor.git
cd net-monitor
make up                    # install + start the background collector (once)
make wifi                  # see what network you're on right now
make label NAME="Home"     # (optional) give it a friendly name, once ever
make report SINCE=today    # see what ate your data today
```

That's it. It keeps running in the background from here on; you don't touch
it again until you want to check usage.

## Commands

Run `make` with no arguments to see this list live, plus knob syntax.

| Command | What it does |
|---|---|
| `make up` | Installs the launch agent and starts collecting. Survives reboots. |
| `make down` | Stops collecting and removes the launch agent. |
| `make restart` | Restarts the collector process. |
| `make status` | Shows whether the agent is loaded and the collector is running. |
| `make report` | Prints the usage breakdown. See [report knobs](#report-knobs). |
| `make wifi` | Shows your current network and **all-time** totals per network. |
| `make label NAME="..."` | Attaches a friendly name to whatever network you're on right now. One-time per network, not per connection. |
| `make raw` | Tails the raw data file live. |
| `make clean` | Empties the collected data (irreversible - see [Data lifecycle](#data-lifecycle)). |

### Report knobs

```sh
make report                          # last 1 hour, all networks
make report SINCE=30m                # last 30 minutes
make report SINCE=2h                 # last 2 hours
make report SINCE=3d                 # last 3 days
make report SINCE=today              # since midnight
make report NET="Home"               # only this network (label or raw gateway IP)
make report SINCE=today NET="Home"   # combine time + network filters
```

`SINCE` accepts a number plus a unit (`s`, `m`, `h`, `d`) or the literal word
`today`. `NET` matches either a label you've set with `make label`, or a raw
gateway IP directly, case-insensitively.

### Example output

```
$ make report SINCE=today NET="Home"

  Data usage today  (network: Home)
  ------------------------------------------------------------
  app                            total        down        up
  ------------------------------------------------------------
  Claude Code                 48.81 MB   149.33 KB  48.66 MB
  VS Code                      5.46 MB     1.26 MB   4.21 MB
  ChatGPT Atlas                5.31 MB     4.66 MB 661.52 KB
  Google Chrome                4.88 MB     2.33 MB   2.55 MB
  Codex CLI                    1.58 MB     1.51 MB  72.53 KB
  Tailscale                  736.77 KB   344.53 KB 392.24 KB
  ------------------------------------------------------------
  TOTAL                       67.98 MB    10.90 MB  57.09 MB
  window: 31 min of samples
```

`down`/`up` split lets you spot asymmetric uploaders (cloud sync, backups, AI
tools sending context) versus normal browsing, which is mostly download.

## How it works

```
collect.sh  --every 60s-->  usage.tsv  --aggregated by-->  report.sh
   (nettop)                (raw TSV)                      (readable table)

label.sh  <-->  networks.tsv   (gateway IP -> friendly name, used by
                                 report.sh and wifi.sh to display/filter)
```

- **`collect.sh`**: the background collector. Diffs two `nettop` samples 60
  seconds apart, so it reports bytes moved *during that window* per process,
  not cumulative totals. Appends one row per active process per window to
  `usage.tsv`.
- **`usage.tsv`**: the raw data store. Tab-separated: `epoch  net_key
  process  down_bytes  up_bytes`. Append-only; nothing but `make clean` ever
  removes rows from it.
- **`report.sh`**: reads `usage.tsv`, filters by time and network, folds
  process names into readable app names (see [Process name
  mapping](#process-name-mapping)), sorts by total bytes, prints a table.
- **`wifi.sh`**: shows the current network and an unfiltered, all-time total
  per network, no time window.
- **`label.sh`**: appends/updates a row in `networks.tsv` mapping a gateway IP
  to a name you choose. `report.sh` and `wifi.sh` both consult this file to
  display names instead of raw IPs, and to let you filter by name.
- **`netmonitor.plist.template`**: the `launchd` LaunchAgent definition.
  `make up` fills in the folder you cloned into and installs it to
  `~/Library/LaunchAgents/local.netmonitor.plist`, so it works from any
  location. `RunAtLoad` + `KeepAlive` means it starts at login and gets
  relaunched if it ever dies. `make down` removes it.

## How networks are identified

Ideally this tool would just tag samples with the Wi-Fi network name (SSID).
On some Macs, reading the SSID from a plain command-line context is
unreliable, gated behind app-specific permissions that a bare shell script
doesn't have and can't easily acquire (`ipconfig`, `networksetup`, and
`system_profiler` can all fail to return it depending on OS version,
entitlements, and MDM policy).

Rather than depend on that, the tool fingerprints your current network by its
**default gateway IP** (`route -n get default`), which requires no special
permission and updates automatically the instant you switch networks.

**Trade-off:** two genuinely different physical networks that happen to share
the same gateway IP (e.g., two different home routers both defaulting to
`192.168.1.1`) would be indistinguishable and merge into one bucket. In
practice this hasn't been an issue, mobile hotspot and home/office networks
almost always have distinct gateway addresses.

Because the fingerprint is just a number, `make label` lets you attach a
human name to it once. That label is permanent until you relabel it, no
matter how many times you reconnect to that same network.

## Data lifecycle

- `usage.tsv` grows forever unless you run `make clean`, which empties it.
  This is irreversible: there's no backup, no undo.
- `make up` / `make down` / `make restart` never touch `usage.tsv`, only the
  collector process and the launch agent registration.
- `networks.tsv` (your name labels) is separate from `usage.tsv` and is not
  affected by `make clean`.
- If you reformat/rebuild the tool's data format in the future, remember old
  rows under the old format won't retroactively match the new one, decide
  explicitly whether to purge them or let them sit as inert history.

## Process name mapping

`report.sh` collapses noisy process names into readable ones via a small
`friendly()` function: e.g. any `claude`-version-numbered process becomes
"Claude Code", `Code Helper*` becomes "VS Code", etc. Anything unmapped is
shown as-is (with its trailing `.PID` stripped). Edit the `friendly()`
function in `report.sh` to add your own mappings.

## Requirements

- macOS (uses `nettop`, `route`, `launchd`, all built-in, no dependencies to
  install).
- `make`.

## Files

```
collect.sh                    background collector (runs via launchd)
report.sh                     time/network-filtered usage report
wifi.sh                       current network + all-time totals
label.sh                      attach a friendly name to a gateway IP
netmonitor.plist.template     launchd LaunchAgent template (filled in by make up)
Makefile                      command surface (make up/down/report/...)
usage.tsv                     raw collected data (gitignored)
networks.tsv                  your gateway IP -> name labels (gitignored, created by make label)
netmonitor.out / .err         collector stdout/stderr (gitignored)
```

## Known limitations

- Gateway-IP fingerprinting (not true SSID) means networks sharing a gateway
  IP are indistinguishable, see [above](#how-networks-are-identified).
- No history before the collector was first installed/running, and any
  `make clean` erases everything before it, macOS itself keeps no historical
  per-app network ledger to backfill from.
- 60-second sampling window: very short-lived processes that start and exit
  within a window may be under- or over-counted at the boundaries.
- If `ipconfig getsummary` reliably returns the real SSID on your machine,
  you can swap `collect.sh`'s `current_net()` to read it directly and drop
  the gateway-IP indirection entirely.
