#!/usr/bin/env bash
# Build the staged device-only IPA, verify it, and copy only completed assets.
# No upload, distribution signing, private keys or provisioning credentials.
set -euo pipefail
stage="${1:?staged source directory}"
variant="${2:?local or widgets}"
dist="${3:?asset output directory}"
repo="${4:?source checkout directory}"
sha="${5:?exact source SHA}"
case "$variant" in
  local) suffix="local-unsigned" ;;
  widgets) suffix="widgets-adhoc-resign" ;;
  *) echo "Unexpected variant: $variant" >&2; exit 2 ;;
esac
[[ "$sha" =~ ^[0-9a-f]{40}$ ]]
prefix="Kado-QA-${sha:0:12}-$suffix"
work="$(mktemp -d "${RUNNER_TEMP:?}/kado-device-$variant.XXXXXX")"
trap 'rm -rf "$work"' EXIT
[[ -d "$stage" && -d "$dist" ]]
test ! -e "$dist/$prefix.ipa"

# Stage verification happens before builds; the Stage folder may now hold
# generated Xcode files. Preserve the exact checked manifest for delivery.
xcodebuild build \
  -project "$stage/Kado.xcodeproj" -scheme Kado \
  -configuration Release -destination 'generic/platform=iOS' \
  -derivedDataPath "$work/derived" \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY='' DEVELOPMENT_TEAM=''

built="$work/derived/Build/Products/Release-iphoneos/Kado.app"
test -d "$built"
mkdir -p "$work/Payload"
ditto "$built" "$work/Payload/Kado.app"
app="$work/Payload/Kado.app"

# License notices must accompany every downloadable IPA itself, not only
# the separately downloadable release assets. Add before signing.
cp "$repo/LICENSE" "$app/LICENSE"
cp "$repo/Scripts/OFL-Fraunces.txt" "$app/OFL-Fraunces.txt"
cp "$repo/Scripts/THIRD_PARTY_NOTICES.md" "$app/THIRD_PARTY_NOTICES.md"

if [[ "$variant" == widgets ]]; then
  # The Personal Team signer needs the isolated App Group request in both
  # Mach-O signatures. These are placeholder ad-hoc signatures, not
  # usable provisioning signatures. Sign embedded code innermost first.
  extension="$app/PlugIns/KadoWidgets.appex"
  # Xcode naming can vary; accept exactly a single immediate widget .appex
  # and validate its identifier/extension kind in the verifier.
  shopt -s nullglob
  extensions=("$app"/PlugIns/*.appex)
  [[ "${#extensions[@]}" == 1 ]]
  extension="${extensions[0]}"
  while IFS= read -r -d '' item; do
    codesign --force --sign - --generate-entitlement-der "$item"
  done < <(find "$app" -depth \( -type d -name '*.framework' -o -type f -name '*.dylib' \) -print0)
  codesign --force --sign - --generate-entitlement-der \
    --entitlements "$stage/KadoWidgetsExtension.entitlements" "$extension"
  codesign --force --sign - --generate-entitlement-der \
    --entitlements "$stage/Kado/Kado.entitlements" "$app"
  codesign --verify --deep --strict "$app"
else
  # The staged target explicitly removes the extension dependency/embed
  # phase. Never silently strip a mis-built extension here.
  test -z "$(find "$app" -name '*.appex' -print -quit)"
fi

# ZIP root is exactly Payload/. Do not include generated Xcode results,
# .git, provisioning files or private keys.
(
  cd "$work"
  ditto -c -k --norsrc --keepParent Payload "$prefix.ipa"
)
unzip -tq "$work/$prefix.ipa"
python3 "$repo/Scripts/verify-personal-ipa.py" package \
  --app "$app" --ipa "$work/$prefix.ipa" --variant "$variant" \
  --output "$work/$prefix.package.json"

# Nothing is copied until the entire variant's package check succeeded.
cp "$work/$prefix.ipa" "$work/$prefix.package.json" "$dist/"
cp "$stage/PERSONAL_TEAM_STAGE.json" "$dist/$prefix.stage.json"
