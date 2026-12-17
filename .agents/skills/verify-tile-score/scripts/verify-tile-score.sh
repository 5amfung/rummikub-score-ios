#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../../../.." && pwd)"
PROJECT_PATH="$REPO_ROOT/Tile Score.xcodeproj"
SCHEME="Tile Score"
BUNDLE_PREFIX="co.sfng.tilescore.verify."
LOCK_DIR="/tmp/tile-score-verify-locks"

usage() {
	cat <<'EOF'
Usage:
  verify-tile-score.sh prepare --udid <SIMULATOR_UDID> [--run-id <RUN_ID>] [--evidence-dir <DIR>]
  verify-tile-score.sh doctor --run-dir <RUN_DIR> [--agent-device <AGENT_DEVICE_CMD>]
  verify-tile-score.sh inspect-store --run-dir <RUN_DIR> [--out <FILE>]
  verify-tile-score.sh seed-damaged --run-dir <RUN_DIR> [--kind invalid-json|invalid-round]
  verify-tile-score.sh reset-store --run-dir <RUN_DIR>
  verify-tile-score.sh cleanup --run-dir <RUN_DIR>
EOF
}

die() {
	printf 'error: %s\n' "$*" >&2
	exit 1
}

require_value() {
	local flag="$1"
	local val="${2:-}"
	[[ -n "$val" ]] || die "missing value for $flag"
}

sanitize_bundle_segment() {
	local raw="$1"
	local cleaned
	cleaned="$(printf '%s' "$raw" | tr '[:upper:]_' '[:lower:]-' | sed -E 's/[^a-z0-9-]+/-/g; s/^-+//; s/-+$//')"
	[[ -n "$cleaned" ]] || die "run-id produced an empty bundle segment"
	if [[ ! "$cleaned" =~ ^[a-z] ]]; then
		cleaned="r-$cleaned"
	fi
	printf '%s' "$cleaned"
}

read_min_ios() {
	plutil -extract build-settings.IPHONEOS_DEPLOYMENT_TARGET raw "$PROJECT_PATH/project.xcproj"
}

check_simulator() {
	local udid="$1"
	local min_ios="$2"
	python3 - "$udid" "$min_ios" <<'PY'
import json
import re
import subprocess
import sys

udid, min_ios = sys.argv[1], sys.argv[2]
raw = subprocess.check_output(["xcrun", "simctl", "list", "devices", "-j"], text=True)
data = json.loads(raw)

def parse_ver(text):
    return tuple(int(part) for part in re.split(r"[.-]", text) if part.isdigit())

min_tuple = parse_ver(min_ios)
found = None
for runtime, devices in data.get("devices", {}).items():
    match = re.search(r"SimRuntime\.iOS-(\d+(?:-\d+)*)$", runtime)
    ios_ver = match.group(1).replace("-", ".") if match else None
    for device in devices:
        if device.get("udid") == udid:
            found = (device, runtime, ios_ver)
            break
    if found:
        break

if not found:
    print(f"simulator UDID not found: {udid}", file=sys.stderr)
    sys.exit(1)

device, runtime, ios_ver = found
if not device.get("isAvailable", False):
    print(f"simulator {udid} ({device.get('name')}) is not available", file=sys.stderr)
    sys.exit(1)
if device.get("state") != "Booted":
    print(f"simulator {udid} ({device.get('name')}) state is {device.get('state')}, expected Booted", file=sys.stderr)
    sys.exit(1)
if not ios_ver:
    print(f"simulator {udid} runtime is {runtime}, expected an iOS runtime", file=sys.stderr)
    sys.exit(1)
if parse_ver(ios_ver) < min_tuple:
    print(f"simulator {udid} runs iOS {ios_ver}, below minimum {min_ios}", file=sys.stderr)
    sys.exit(1)

print(f"{device.get('name')}\t{ios_ver}\t{device.get('deviceTypeIdentifier', '')}")
PY
}

app_fingerprint() {
	local app_bundle="$1"
	python3 - "$app_bundle" <<'PY'
import hashlib
import os
import sys

bundle = sys.argv[1]
h = hashlib.sha256()
targets = ["Info.plist", "Tile Score", "Tile Score.debug.dylib"]
found_binary = False
for rel in targets:
    path = os.path.join(bundle, rel)
    if os.path.isfile(path):
        if rel in ("Tile Score", "Tile Score.debug.dylib"):
            found_binary = True
        h.update(rel.encode("utf-8"))
        h.update(b"\0")
        with open(path, "rb") as fh:
            while True:
                chunk = fh.read(65536)
                if not chunk:
                    break
                h.update(chunk)
        h.update(b"\0")
if not found_binary:
    print(f"app executable missing under {bundle}", file=sys.stderr)
    sys.exit(1)
print(h.hexdigest())
PY
}

is_subpath() {
	local candidate="$1"
	local base="$2"
	python3 - "$candidate" "$base" <<'PY'
import os
import sys

cand = os.path.realpath(sys.argv[1])
base = os.path.realpath(sys.argv[2])
try:
    common = os.path.commonpath([cand, base])
except ValueError:
    sys.exit(1)
sys.exit(0 if common == base else 1)
PY
}

load_run_env() {
	local run_dir="$1"
	local env_file="$run_dir/run.env"
	[[ -f "$env_file" ]] || die "run manifest not found: $env_file"
	# shellcheck source=/dev/null
	source "$env_file"
	[[ "${BUNDLE_ID:-}" == "${BUNDLE_PREFIX}"* ]] || die "refusing to operate on non-verification bundle ID: ${BUNDLE_ID:-<empty>}"
	[[ -n "${UDID:-}" ]] || die "manifest missing UDID"
	[[ -n "${RUN_ID:-}" ]] || die "manifest missing RUN_ID"
	[[ -n "${EVIDENCE_DIR:-}" ]] || die "manifest missing EVIDENCE_DIR"
}

acquire_simulator_lock() {
	local udid="$1"
	local run_id="$2"
	local bundle_id="$3"
	local run_dir="$4"
	mkdir -p "$LOCK_DIR"
	local lock_file="$LOCK_DIR/${udid}.lock"
	if [[ -f "$lock_file" ]]; then
		local existing_run="" existing_bundle="" existing_dir=""
		while IFS='=' read -r key val; do
			case "$key" in
				RUN_ID) existing_run="$val" ;;
				BUNDLE_ID) existing_bundle="$val" ;;
				RUN_DIR) existing_dir="$val" ;;
			esac
		done < "$lock_file"
		if [[ -n "$existing_bundle" ]] && xcrun simctl get_app_container "$udid" "$existing_bundle" app >/dev/null 2>&1; then
			die "simulator $udid is already claimed by verification run $existing_run ($existing_bundle). Use a different simulator or run cleanup on ${existing_dir:-<unknown>} first."
		fi
		rm -f "$lock_file"
	fi
	cat > "$lock_file" <<EOF
RUN_ID=$run_id
BUNDLE_ID=$bundle_id
RUN_DIR=$run_dir
EOF
}

release_simulator_lock() {
	local udid="$1"
	local run_id="$2"
	local lock_file="$LOCK_DIR/${udid}.lock"
	if [[ -f "$lock_file" ]]; then
		if grep -qx "RUN_ID=${run_id}" "$lock_file"; then
			rm -f "$lock_file"
		fi
	fi
}

cmd_prepare() {
	local udid=""
	local run_id=""
	local evidence_dir=""
	while [[ $# -gt 0 ]]; do
		case "$1" in
			--udid) require_value "$1" "${2:-}"; udid="$2"; shift 2 ;;
			--run-id) require_value "$1" "${2:-}"; run_id="$2"; shift 2 ;;
			--evidence-dir) require_value "$1" "${2:-}"; evidence_dir="$2"; shift 2 ;;
			*) die "unknown argument for prepare: $1" ;;
		esac
	done
	[[ -n "$udid" ]] || die "prepare requires --udid <SIMULATOR_UDID>"

	if [[ -z "$run_id" ]]; then
		run_id="$(date +%Y%m%d-%H%M%S)-$$"
	fi
	local segment
	segment="$(sanitize_bundle_segment "$run_id")"
	local bundle_id="${BUNDLE_PREFIX}${segment}"
	local run_dir="/tmp/tile-score-verify-${segment}"
	if [[ -z "$evidence_dir" ]]; then
		evidence_dir="/tmp/tile-score-verify-evidence/${segment}"
	fi

	if is_subpath "$evidence_dir" "$run_dir"; then
		die "evidence directory ($evidence_dir) must not be inside scratch run directory ($run_dir)"
	fi

	local min_ios sim_info sim_name sim_ios sim_type
	min_ios="$(read_min_ios)"
	sim_info="$(check_simulator "$udid" "$min_ios")"
	IFS=$'\t' read -r sim_name sim_ios sim_type <<< "$sim_info"

	acquire_simulator_lock "$udid" "$run_id" "$bundle_id" "$run_dir"
	mkdir -p "$run_dir" "$evidence_dir"

	local derived_data="$run_dir/DerivedData"
	local build_log="$run_dir/xcodebuild.log"
	if ! xcodebuild \
		-project "$PROJECT_PATH" \
		-scheme "$SCHEME" \
		-configuration Debug \
		-derivedDataPath "$derived_data" \
		-destination "id=$udid" \
		PRODUCT_BUNDLE_IDENTIFIER="$bundle_id" \
		build > "$build_log" 2>&1; then
		printf 'xcodebuild failed. Last 40 lines of %s:\n' "$build_log" >&2
		tail -n 40 "$build_log" >&2 || true
		release_simulator_lock "$udid" "$run_id"
		exit 1
	fi

	local app_path="$derived_data/Build/Products/Debug-iphonesimulator/Tile Score.app"
	[[ -d "$app_path" ]] || {
		release_simulator_lock "$udid" "$run_id"
		die "built app bundle not found: $app_path"
	}

	local fingerprint
	fingerprint="$(app_fingerprint "$app_path")"

	xcrun simctl uninstall "$udid" "$bundle_id" >/dev/null 2>&1 || true
	xcrun simctl install "$udid" "$app_path"

	local data_container
	data_container="$(xcrun simctl get_app_container "$udid" "$bundle_id" data)"
	if [[ -e "$data_container/Library/Application Support/games.json" ]]; then
		die "fresh install unexpectedly contains games.json at $data_container/Library/Application Support/games.json"
	fi

	cat > "$run_dir/run.env" <<EOF
RUN_ID=$(printf '%q' "$run_id")
UDID=$(printf '%q' "$udid")
SIM_NAME=$(printf '%q' "$sim_name")
SIM_IOS=$(printf '%q' "$sim_ios")
SIM_TYPE=$(printf '%q' "$sim_type")
MIN_IOS=$(printf '%q' "$min_ios")
BUNDLE_ID=$(printf '%q' "$bundle_id")
RUN_DIR=$(printf '%q' "$run_dir")
DERIVED_DATA=$(printf '%q' "$derived_data")
APP_PATH=$(printf '%q' "$app_path")
APP_FINGERPRINT=$(printf '%q' "$fingerprint")
EVIDENCE_DIR=$(printf '%q' "$evidence_dir")
REPO_ROOT=$(printf '%q' "$REPO_ROOT")
EOF

	printf 'Prepared Tile Score verification build\n'
	printf 'RUN_ID=%s\n' "$run_id"
	printf 'SIMULATOR=%s (iOS %s, %s)\n' "$sim_name" "$sim_ios" "$udid"
	printf 'BUNDLE_ID=%s\n' "$bundle_id"
	printf 'RUN_DIR=%s\n' "$run_dir"
	printf 'EVIDENCE_DIR=%s\n' "$evidence_dir"
	printf 'APP_FINGERPRINT=%s\n' "$fingerprint"
}

cmd_doctor() {
	local run_dir=""
	local agent_device="${AGENT_DEVICE:-}"
	while [[ $# -gt 0 ]]; do
		case "$1" in
			--run-dir) require_value "$1" "${2:-}"; run_dir="$2"; shift 2 ;;
			--agent-device) require_value "$1" "${2:-}"; agent_device="$2"; shift 2 ;;
			*) die "unknown argument for doctor: $1" ;;
		esac
	done
	[[ -n "$run_dir" ]] || die "doctor requires --run-dir <RUN_DIR>"
	load_run_env "$run_dir"

	local min_ios sim_info sim_name sim_ios sim_type
	min_ios="$(read_min_ios)"
	sim_info="$(check_simulator "$UDID" "$min_ios")"
	IFS=$'\t' read -r sim_name sim_ios sim_type <<< "$sim_info"

	local installed_app installed_bundle installed_fp
	installed_app="$(xcrun simctl get_app_container "$UDID" "$BUNDLE_ID" app 2>/dev/null)" || die "verification bundle $BUNDLE_ID is not installed on $UDID"
	installed_bundle="$(plutil -extract CFBundleIdentifier raw "$installed_app/Info.plist")"
	[[ "$installed_bundle" == "$BUNDLE_ID" ]] || die "installed Info.plist bundle ID ($installed_bundle) does not match $BUNDLE_ID"
	installed_fp="$(app_fingerprint "$installed_app")"
	[[ "$installed_fp" == "$APP_FINGERPRINT" ]] || die "installed binary fingerprint ($installed_fp) does not match built fingerprint ($APP_FINGERPRINT)"

	local data_container support_dir store_status
	data_container="$(xcrun simctl get_app_container "$UDID" "$BUNDLE_ID" data)"
	support_dir="$data_container/Library/Application Support"
	store_status="$(python3 - "$support_dir" <<'PY'
import glob
import json
import os
import sys

support_dir = sys.argv[1]
games_path = os.path.join(support_dir, "games.json")
backups = sorted(glob.glob(os.path.join(support_dir, "games-backup-*.json")))
if not os.path.exists(games_path):
    print(f"empty (no games.json, backups={len(backups)})")
else:
    try:
        with open(games_path, "r", encoding="utf-8") as fh:
            payload = json.load(fh)
        games = payload.get("games", [])
        active_id = payload.get("activeID")
        print(f"valid (games={len(games)}, active={'yes' if active_id else 'no'}, backups={len(backups)})")
    except Exception as exc:
        print(f"damaged ({exc.__class__.__name__}, backups={len(backups)})")
PY
)"

	local foreground_status="unchecked (pass --agent-device <cmd> to verify foreground app)"
	if [[ -n "$agent_device" ]]; then
		foreground_status="$(python3 - "$agent_device" "$UDID" "$BUNDLE_ID" <<'PY'
import json
import subprocess
import sys
import time

agent_device, expected_udid, expected_bundle = sys.argv[1], sys.argv[2], sys.argv[3]
last_data = None
for attempt in range(4):
    raw = subprocess.check_output([agent_device, "appstate", "--json"], text=True)
    payload = json.loads(raw)
    if not payload.get("success"):
        print(f"appstate failed: {payload}", file=sys.stderr)
        sys.exit(1)
    data = payload.get("data", {})
    last_data = data
    if data.get("state") == "runningForeground":
        break
    if data.get("state") is not None:
        break
    if attempt < 3:
        time.sleep(0.5)

actual_udid = last_data.get("device_udid")
actual_bundle = last_data.get("appBundleId")
actual_state = last_data.get("state")
actual_source = last_data.get("source")
if actual_udid != expected_udid:
    print(f"agent-device targets UDID {actual_udid}, expected {expected_udid}", file=sys.stderr)
    sys.exit(1)
if actual_bundle != expected_bundle:
    print(f"foreground app is {actual_bundle}, expected {expected_bundle}. Run open {expected_bundle} first.", file=sys.stderr)
    sys.exit(1)
if actual_state == "runningForeground":
    print(f"{actual_state} ({actual_bundle})")
elif actual_state is None and actual_source == "session":
    print(f"sessionActive ({actual_bundle})")
else:
    print(f"app state is {actual_state} (source={actual_source}), expected runningForeground", file=sys.stderr)
    sys.exit(1)
PY
)"
	fi

	printf 'OK Tile Score verification instance is ready\n'
	printf 'SIMULATOR=%s (iOS %s, %s)\n' "$sim_name" "$sim_ios" "$UDID"
	printf 'BUNDLE_ID=%s\n' "$BUNDLE_ID"
	printf 'BUILD_MATCH=verified (%s)\n' "${installed_fp:0:12}"
	printf 'FOREGROUND=%s\n' "$foreground_status"
	printf 'STORE=%s\n' "$store_status"
	printf 'DATA_CONTAINER=%s\n' "$data_container"
	printf 'EVIDENCE_DIR=%s\n' "$EVIDENCE_DIR"
}

cmd_inspect_store() {
	local run_dir=""
	local out_file=""
	while [[ $# -gt 0 ]]; do
		case "$1" in
			--run-dir) require_value "$1" "${2:-}"; run_dir="$2"; shift 2 ;;
			--out) require_value "$1" "${2:-}"; out_file="$2"; shift 2 ;;
			*) die "unknown argument for inspect-store: $1" ;;
		esac
	done
	[[ -n "$run_dir" ]] || die "inspect-store requires --run-dir <RUN_DIR>"
	load_run_env "$run_dir"

	local data_container
	data_container="$(xcrun simctl get_app_container "$UDID" "$BUNDLE_ID" data)"
	local json_out
	json_out="$(python3 - "$data_container" "$BUNDLE_ID" "$UDID" <<'PY'
import glob
import json
import os
import sys

container, bundle_id, udid = sys.argv[1], sys.argv[2], sys.argv[3]
support_dir = os.path.join(container, "Library", "Application Support")
games_path = os.path.join(support_dir, "games.json")

result = {
    "udid": udid,
    "bundleId": bundle_id,
    "supportDir": support_dir,
    "gamesJsonExists": os.path.exists(games_path),
    "gamesJsonValid": False,
    "gamesJson": None,
    "gamesRaw": None,
    "backups": [],
}

if os.path.exists(games_path):
    with open(games_path, "r", encoding="utf-8", errors="replace") as fh:
        raw = fh.read()
    try:
        result["gamesJson"] = json.loads(raw)
        result["gamesJsonValid"] = True
    except json.JSONDecodeError:
        result["gamesRaw"] = raw

for path in sorted(glob.glob(os.path.join(support_dir, "games-backup-*.json"))):
    with open(path, "r", encoding="utf-8", errors="replace") as fh:
        content = fh.read()
    result["backups"].append({
        "name": os.path.basename(path),
        "bytes": os.path.getsize(path),
        "content": content,
    })

print(json.dumps(result, indent=2, sort_keys=True))
PY
)"
	if [[ -n "$out_file" ]]; then
		mkdir -p "$(dirname "$out_file")"
		printf '%s\n' "$json_out" > "$out_file"
	fi
	printf '%s\n' "$json_out"
}

cmd_seed_damaged() {
	local run_dir=""
	local kind="invalid-json"
	while [[ $# -gt 0 ]]; do
		case "$1" in
			--run-dir) require_value "$1" "${2:-}"; run_dir="$2"; shift 2 ;;
			--kind) require_value "$1" "${2:-}"; kind="$2"; shift 2 ;;
			*) die "unknown argument for seed-damaged: $1" ;;
		esac
	done
	[[ -n "$run_dir" ]] || die "seed-damaged requires --run-dir <RUN_DIR>"
	load_run_env "$run_dir"

	local data_container support_dir target
	data_container="$(xcrun simctl get_app_container "$UDID" "$BUNDLE_ID" data)"
	support_dir="$data_container/Library/Application Support"
	mkdir -p "$support_dir"
	target="$support_dir/games.json"

	case "$kind" in
		invalid-json)
			printf '%s' 'not valid json' > "$target"
			;;
		invalid-round)
			cat > "$target" <<'EOF'
{"games":[{"id":"23438125-37C7-43A0-85B4-715534CA8505","created":0,"seconds":60,"names":{"first":"Ana","second":"Bo","third":"Cy","fourth":"Dee"},"rounds":[{"winner":3,"penalties":{"first":-10,"second":20,"third":30,"fourth":0}}]}]}
EOF
			;;
		*)
			die "unknown --kind value: $kind (expected invalid-json or invalid-round)"
			;;
	esac

	printf 'Seeded damaged store (%s) at %s\n' "$kind" "$target"
}

cmd_reset_store() {
	local run_dir=""
	while [[ $# -gt 0 ]]; do
		case "$1" in
			--run-dir) require_value "$1" "${2:-}"; run_dir="$2"; shift 2 ;;
			*) die "unknown argument for reset-store: $1" ;;
		esac
	done
	[[ -n "$run_dir" ]] || die "reset-store requires --run-dir <RUN_DIR>"
	load_run_env "$run_dir"

	local data_container support_dir
	data_container="$(xcrun simctl get_app_container "$UDID" "$BUNDLE_ID" data)"
	support_dir="$data_container/Library/Application Support"
	rm -f "$support_dir/games.json" "$support_dir"/games-backup-*.json
	printf 'Cleared verification store at %s\n' "$support_dir"
}

cmd_cleanup() {
	local run_dir=""
	while [[ $# -gt 0 ]]; do
		case "$1" in
			--run-dir) require_value "$1" "${2:-}"; run_dir="$2"; shift 2 ;;
			*) die "unknown argument for cleanup: $1" ;;
		esac
	done
	[[ -n "$run_dir" ]] || die "cleanup requires --run-dir <RUN_DIR>"
	if [[ ! -f "$run_dir/run.env" ]]; then
		printf 'Nothing to clean up: %s/run.env does not exist\n' "$run_dir"
		exit 0
	fi
	load_run_env "$run_dir"

	[[ "$RUN_DIR" == /tmp/tile-score-verify-* ]] || die "refusing to delete unexpected run directory: $RUN_DIR"
	if is_subpath "$EVIDENCE_DIR" "$RUN_DIR"; then
		die "refusing to delete run directory because evidence directory ($EVIDENCE_DIR) is inside it"
	fi

	xcrun simctl uninstall "$UDID" "$BUNDLE_ID" >/dev/null 2>&1 || true
	release_simulator_lock "$UDID" "$RUN_ID"
	rm -rf "$RUN_DIR"

	local evidence_count="0"
	if [[ -d "$EVIDENCE_DIR" ]]; then
		evidence_count="$(find "$EVIDENCE_DIR" -type f | wc -l | tr -d ' ')"
	fi
	printf 'Cleaned up %s on %s and removed %s\n' "$BUNDLE_ID" "$UDID" "$RUN_DIR"
	printf 'Preserved evidence at %s (%s files)\n' "$EVIDENCE_DIR" "$evidence_count"
}

main() {
	local subcommand="${1:-}"
	[[ -n "$subcommand" ]] || { usage >&2; exit 1; }
	shift
	case "$subcommand" in
		prepare) cmd_prepare "$@" ;;
		doctor) cmd_doctor "$@" ;;
		inspect-store) cmd_inspect_store "$@" ;;
		seed-damaged) cmd_seed_damaged "$@" ;;
		reset-store) cmd_reset_store "$@" ;;
		cleanup) cmd_cleanup "$@" ;;
		-h|--help|help) usage ;;
		*) die "unknown subcommand: $subcommand" ;;
	esac
}

main "$@"
