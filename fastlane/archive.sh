#!/bin/bash
set -euo pipefail
umask 077
cd "$(dirname "$0")/.."

version=$1
build=$2
dir=$3
keychain="$dir/signing.keychain-db"
password=$(openssl rand -hex 32)
profiles="$HOME/Library/Developer/Xcode/UserData/Provisioning Profiles"
profile=
original=()
while IFS='"' read -r _ path _; do
  if [[ -n "$path" ]]; then original+=("$path"); fi
done < <(security list-keychains -d user)
[[ ${#original[@]} -gt 0 ]] || { echo "Cannot read the keychain search list" >&2; exit 1; }

cleanup() {
  if [[ -n "$profile" ]]; then rm -f "$profile"; fi
  security list-keychains -d user -s "${original[@]}"
  security delete-keychain "$keychain"
}

printf %s "$IOS_DISTRIBUTION_CERTIFICATE_BASE64" | base64 -D > "$dir/distribution.p12"
printf %s "$IOS_PROVISIONING_PROFILE_BASE64" | base64 -D > "$dir/profile.mobileprovision"
security create-keychain -p "$password" "$keychain"
trap cleanup EXIT
security set-keychain-settings -lut 3600 "$keychain"
security unlock-keychain -p "$password" "$keychain"
security list-keychains -d user -s "$keychain" "${original[@]}"
security import "$dir/distribution.p12" -k "$keychain" -P "$IOS_DISTRIBUTION_CERTIFICATE_PASSWORD" -T /usr/bin/codesign
rm -f "$dir/distribution.p12"
security set-key-partition-list -S apple-tool:,apple:,codesign: -s -k "$password" "$keychain"
unset IOS_DISTRIBUTION_CERTIFICATE_BASE64 IOS_DISTRIBUTION_CERTIFICATE_PASSWORD IOS_PROVISIONING_PROFILE_BASE64

security cms -D -i "$dir/profile.mobileprovision" > "$dir/profile.plist"
uuid=$(plutil -extract UUID raw "$dir/profile.plist")
[[ "$uuid" =~ ^[0-9A-Fa-f-]{36}$ ]]
[[ "$(plutil -extract Entitlements.application-identifier raw "$dir/profile.plist")" == "7L6S5824AF.co.sfng.tilescore" ]]
mkdir -p "$profiles"
[[ ! -e "$profiles/$uuid.mobileprovision" ]]
profile="$profiles/$uuid.mobileprovision"
cp "$dir/profile.mobileprovision" "$profile"

xcodebuild archive -project "Tile Score.xcodeproj" -scheme "Tile Score" -configuration Release \
  -destination 'generic/platform=iOS' -archivePath "$dir/Tile Score.xcarchive" \
  CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY="Apple Distribution" DEVELOPMENT_TEAM=7L6S5824AF \
  PROVISIONING_PROFILE_SPECIFIER="$uuid" MARKETING_VERSION="$version" CURRENT_PROJECT_VERSION="$build"

cat > "$dir/ExportOptions.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
  <key>method</key><string>app-store-connect</string>
  <key>teamID</key><string>7L6S5824AF</string>
  <key>signingStyle</key><string>manual</string>
  <key>signingCertificate</key><string>Apple Distribution</string>
  <key>provisioningProfiles</key><dict>
    <key>co.sfng.tilescore</key><string>$uuid</string>
  </dict>
  <key>manageAppVersionAndBuildNumber</key><false/>
</dict></plist>
PLIST
xcodebuild -exportArchive -archivePath "$dir/Tile Score.xcarchive" \
  -exportOptionsPlist "$dir/ExportOptions.plist" -exportPath "$dir/export"
