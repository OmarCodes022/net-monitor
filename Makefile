# net-monitor - local per-process wifi usage logger
# Everything runs locally via nettop/route; no network data is consumed.
# Networks are auto-detected by gateway IP (SSID reads are unreliable on this
# Mac, see README). Attach a friendly name once with `make label`.

LABEL     := local.netmonitor
PLIST     := $(LABEL).plist
TEMPLATE  := netmonitor.plist.template
HERE      := $(patsubst %/,%,$(dir $(abspath $(lastword $(MAKEFILE_LIST)))))
AGENT_DIR := $(HOME)/Library/LaunchAgents
INSTALLED := $(AGENT_DIR)/$(PLIST)
DOMAIN    := gui/$(shell id -u)
DATA      := $(HERE)/usage.tsv

# report knobs:  make report SINCE=2h NET="MyHotspot"
SINCE ?= 1h
NET   ?=
NAME  ?=

.DEFAULT_GOAL := help

help: ## show this help
	@grep -E '^[a-z-]+:.*## ' $(MAKEFILE_LIST) | sed 's/:.*## /\t/' | awk -F'\t' '{printf "  \033[36m%-10s\033[0m %s\n", $$1, $$2}'
	@echo "  report knobs: SINCE=30s|45m|2h|3d|today   NET=\"gateway IP or label\""

up: ## install the launch agent and start collecting (survives reboot)
	@mkdir -p $(AGENT_DIR)
	@sed -e "s#__HERE__#$(HERE)#g" -e "s#__LABEL__#$(LABEL)#g" $(HERE)/$(TEMPLATE) > $(INSTALLED)
	@launchctl bootout $(DOMAIN)/$(LABEL) 2>/dev/null || true
	@launchctl bootstrap $(DOMAIN) $(INSTALLED)
	@echo "up: $(LABEL) loaded, collecting to $(DATA)"

down: ## stop collecting and remove the launch agent
	@launchctl bootout $(DOMAIN)/$(LABEL) 2>/dev/null || true
	@rm -f $(INSTALLED)
	@echo "down: $(LABEL) unloaded and removed"

restart: ## restart the collector
	@launchctl kickstart -k $(DOMAIN)/$(LABEL) && echo "restarted"

status: ## show whether the agent is loaded and running
	@launchctl print $(DOMAIN)/$(LABEL) 2>/dev/null | grep -E 'state =|pid =' || echo "not loaded"
	@pgrep -fl collect.sh || echo "(collector not running)"

report: ## what did I spend data on? (SINCE=1h NET="")
	@SINCE="$(SINCE)" NET="$(NET)" bash $(HERE)/report.sh

wifi: ## show current network and totals per network
	@bash $(HERE)/wifi.sh

label: ## attach a friendly name to the current network: make label NAME="Home"
	@bash $(HERE)/label.sh --current "$(NAME)"

raw: ## follow the raw data feed live
	@tail -f $(DATA)

clean: ## empty the collected data
	@: > $(DATA) && echo "data cleared"

.PHONY: help up down restart status report wifi label raw clean
