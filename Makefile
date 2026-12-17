SHELL := /bin/bash
SCHEME := Tile Score
DERIVED_DATA := .build/DerivedData

BUILD := xcodebuild -scheme "$(SCHEME)" -configuration Debug -derivedDataPath "$(DERIVED_DATA)"

.PHONY: help build test clean simulators run
help:
	@printf '%s\n' \
		'make build       Build the Debug app for iOS Simulator' \
		'make test        Run Swift package tests' \
		'make simulators  List compatible simulators available in Device Hub' \
		'make run         Choose a simulator, build, install, and launch' \
		'make clean       Clean Xcode and Swift package build products'

build:
	$(BUILD) -destination 'generic/platform=iOS Simulator' build

test:
	swift test

clean:
	$(BUILD) -destination 'generic/platform=iOS Simulator' clean
	swift package clean

SIMULATORS := .result.devices | map(.properties) \
	| map(select(.hardware.fidelity == "simulated" and .hardware.osPlatform == "iOS" \
		and .state.bootState == "booted" and .software.osVersionNumber.components >= ($$minimum | split(".") | map(tonumber)))) \
	| sort_by(.state.name, .hardware.udid)[] \
	| [.hardware.udid, .software.osVersionNumber.stringValue, .state.name] | @tsv

simulators run:
	@set -eo pipefail; \
	minimum=$$(plutil -extract build-settings.IPHONEOS_DEPLOYMENT_TARGET raw "$(SCHEME).xcodeproj/project.xcproj"); \
	destinations=$$(xcrun devicectl list devices --quiet --json-output - | jq -r --arg minimum "$$minimum" '$(SIMULATORS)'); \
	if [[ -z "$$destinations" ]]; then \
		echo "Start an iPhone or iPad simulator running iOS $$minimum or later in Xcode's Device Hub." >&2; \
		[[ "$@" == simulators ]] && exit 0; exit 1; \
	fi; \
	while IFS=$$'\t' read -r id os name; do \
		ids+=("$$id"); devices+=("$$name (iOS $$os) [$${id:0:8}]"); \
	done <<< "$$destinations"; \
	if [[ "$@" == simulators ]]; then printf '%s\n' "$${devices[@]}"; exit 0; fi; \
	PS3="Choose a simulator by number: "; \
	select device in "$${devices[@]}"; do \
		if [[ -n "$$device" ]]; then break; fi; \
		echo "Enter a number from the list." >&2; \
	done; \
	[[ -n "$$device" ]] || exit 1; \
	id=$${ids[REPLY-1]}; \
	xcrun simctl bootstatus "$$id" -b; \
	$(BUILD) -destination "id=$$id" build; \
	xcrun simctl install "$$id" "$(DERIVED_DATA)/Build/Products/Debug-iphonesimulator/$(SCHEME).app"; \
	xcrun simctl launch --terminate-running-process "$$id" co.sfng.tilescore
