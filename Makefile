SHELL := /bin/bash
SCHEME := Tile Score
DERIVED_DATA := .build/DerivedData

BUILD := xcodebuild -scheme "$(SCHEME)" -configuration Debug -derivedDataPath "$(DERIVED_DATA)"

.PHONY: help build test clean simulators install run
help:
	@printf '%s\n' \
		'make build       Build the Debug app for iOS Simulator' \
		'make test        Run Swift package tests' \
		'make simulators  List compatible simulators available in Device Hub' \
		'make install     Choose a simulator, boot it, build and install' \
		'make run         Install and launch the app on a chosen simulator' \
		'make clean       Clean Xcode and Swift package build products'

build:
	$(BUILD) -destination 'generic/platform=iOS Simulator' build

test:
	swift test

clean:
	$(BUILD) -destination 'generic/platform=iOS Simulator' clean
	swift package clean

simulators install run:
	@set -eo pipefail; \
	available=$$(xcrun devicectl list devices --quiet --json-output - | \
		jq -r '.result.devices[] | select(.hardwareProperties.reality == "simulated" and .connectionProperties.tunnelState == "connected") | .hardwareProperties.udid'); \
	destinations=$$(xcodebuild -scheme "$(SCHEME)" -showdestinations | \
		sed -En '/Ineligible destinations|Destinations incompatible/q; /platform:iOS Simulator,/s/.*id:([[:xdigit:]-]{36}), *OS:([^,]+), *name:(.*) *\}/\1 \2 \3/p'); \
	while read -r id os name; do \
		[[ -n "$$id" ]] && grep -Fxq "$$id" <<< "$$available" || continue; \
		ids+=("$$id"); devices+=("$$name (iOS $$os) [$${id:0:8}]"); \
	done <<< "$$destinations"; \
	if [[ $${#ids[@]} == 0 ]]; then \
		echo "No compatible simulators available. Start an iPhone or iPad simulator in Xcode's Device Hub and try again." >&2; exit 1; \
	fi; \
	if [[ "$@" == simulators ]]; then printf '%s\n' "$${devices[@]}"; exit 0; fi; \
	PS3="Choose a simulator by number: "; \
	select device in "$${devices[@]}"; do \
		if [[ -n "$$device" ]]; then break; fi; \
		echo "Enter a number from the list." >&2; \
	done; \
	[[ -n "$$device" ]] || exit 1; \
	id=$${ids[REPLY-1]}; \
	xcrun simctl bootstatus "$$id" -b; \
	open -a Simulator --args -CurrentDeviceUDID "$$id"; \
	$(BUILD) -destination "id=$$id" build; \
	xcrun simctl install "$$id" "$(DERIVED_DATA)/Build/Products/Debug-iphonesimulator/$(SCHEME).app"; \
	if [[ "$@" == run ]]; then \
		xcrun simctl launch --terminate-running-process "$$id" co.sfng.tilescore; \
	fi
