# net-monitor - local per-process wifi usage logger
# Everything runs locally via nettop; no network data is consumed.

LABEL     := com.omar.netmonitor
PLIST     := $(LABEL).plist
HERE      := $(patsubst %/,%,$(dir $(abspath $(lastword $(MAKEFILE_LIST)))))
AGENT_DIR := $(HOME)/Library/LaunchAgents
INSTALLED := $(AGENT_DIR)/$(PLIST)
DOMAIN    := gui/$(shell id -u)
LOG       := $(HERE)/net-usage.log

.DEFAULT_GOAL := help

help: ## show this help
	@grep -E '^[a-z-]+:.*## ' $(MAKEFILE_LIST) | sed 's/:.*## /\t/' | awk -F'\t' '{printf "  \033[36m%-10s\033[0m %s\n", $$1, $$2}'

up: ## install the launch agent and start logging (survives reboot)
	@mkdir -p $(AGENT_DIR)
	@cp $(HERE)/$(PLIST) $(INSTALLED)
	@launchctl bootout $(DOMAIN)/$(LABEL) 2>/dev/null || true
	@launchctl bootstrap $(DOMAIN) $(INSTALLED)
	@echo "up: $(LABEL) loaded, logging to $(LOG)"

down: ## stop logging and remove the launch agent
	@launchctl bootout $(DOMAIN)/$(LABEL) 2>/dev/null || true
	@rm -f $(INSTALLED)
	@echo "down: $(LABEL) unloaded and removed"

restart: ## restart the logger
	@launchctl kickstart -k $(DOMAIN)/$(LABEL) && echo "restarted"

status: ## show whether the agent is loaded and running
	@launchctl print $(DOMAIN)/$(LABEL) 2>/dev/null | grep -E 'state =|pid =' || echo "not loaded"
	@pgrep -fl net-usage-log.sh || echo "(logger process not running)"

logs: ## follow the usage log live
	@tail -f $(LOG)

tail: ## show the last usage window
	@awk '/^== /{b=$$0; d=""} /^[^=]/{d=d"\n"$$0} END{print b d}' $(LOG)

clean: ## empty the usage log
	@: > $(LOG) && echo "log cleared"

.PHONY: help up down restart status logs tail clean
