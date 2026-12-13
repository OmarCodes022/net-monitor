# net-monitor

**See which apps are eating your data, per network, on macOS.**

![make report output](docs/report.png)

A background collector samples per-process network usage every 60 seconds with `nettop` and tags it with the network you're on. Ask for a report whenever you want. Handy on a hotspot or a capped plan. Nothing to install: it only uses tools macOS ships with, and it uses no data itself.

## Quick start

```sh
git clone https://github.com/OmarCodes022/net-monitor.git
cd net-monitor
make up                    # start the background collector (survives reboots)
make label NAME="Home"     # optional: name the network you're on, once
make report SINCE=today    # what ate my data today?
```

## Commands

| Command | What it does |
|---|---|
| `make up` / `make down` | Start or stop the background collector |
| `make status` | Is it running? |
| `make report SINCE=2h NET="Home"` | Usage per app. `SINCE`: `30m`, `2h`, `3d`, `today`. `NET`: a label or gateway IP |
| `make wifi` | Current network and all-time totals per network |
| `make label NAME="..."` | Name the current network |
| `make clean` | Delete the collected data (no undo) |

## Good to know

- Networks are identified by their gateway IP, not the Wi-Fi name, because macOS often blocks reading the SSID from a script. Two networks with the same gateway IP get counted together.
- Data lives in `usage.tsv` next to the scripts and grows until you run `make clean`.
- To show your own app names, edit `friendly()` in `report.sh`.
