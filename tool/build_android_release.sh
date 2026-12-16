#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."
flutter_bin="${FLUTTER_BIN:-flutter}"

# Fail fast on a release build that would ship insecure or missing config.
# Values are read without sourcing the file and are never printed.
check_release_env() {
  local env_file="${1:-.env}"
  if [[ ! -f "$env_file" ]]; then
    echo "ERROR: .env is missing. Create it with the production values before a release build." >&2
    return 1
  fi
  local api_base="" reverb_host="" reverb_scheme="" sideload="" raw_value="" seen="" line key value
  while IFS= read -r line || [[ -n "$line" ]]; do
    line="${line%$'\r'}"
    line="${line#"${line%%[![:space:]]*}"}"
    [[ -z "$line" || "$line" == \#* ]] && continue
    line="${line#export }"
    [[ "$line" == *=* ]] || continue
    key="${line%%=*}"
    value="${line#*=}"
    key="${key//[[:space:]]/}"
    value="${value#"${value%%[![:space:]]*}"}"
    value="${value%"${value##*[![:space:]]}"}"
    raw_value="$value"
    if [[ "$value" == \"*\" || "$value" == \'*\' ]]; then
      value="${value:1:${#value}-2}"
    fi
    case "$key" in
      LUVZY_API_BASE_URL | REVERB_HOST | REVERB_SCHEME | LUVZY_SIDELOAD_TEST_BILLING)
        # flutter_dotenv keeps the first value of a duplicated key, so a
        # later override would pass this check but not reach the app.
        if [[ " $seen " == *" $key "* ]]; then
          echo "ERROR: $key appears more than once in .env; keep a single line." >&2
          return 1
        fi
        seen="$seen $key"
        ;;
    esac
    case "$key" in
      LUVZY_API_BASE_URL) api_base="$value" ;;
      REVERB_HOST) reverb_host="$value" ;;
      REVERB_SCHEME) reverb_scheme="$value" ;;
      LUVZY_SIDELOAD_TEST_BILLING) sideload="$raw_value" ;;
    esac
  done < "$env_file"
  if [[ "$api_base" != https://* ]]; then
    echo "ERROR: LUVZY_API_BASE_URL in .env must be set and start with https:// for a release build." >&2
    return 1
  fi
  if [[ -n "$sideload" && "$sideload" != "false" ]]; then
    echo "ERROR: LUVZY_SIDELOAD_TEST_BILLING in .env must be empty or exactly false for a release build (test-only billing)." >&2
    return 1
  fi
  if [[ -n "$reverb_host" && "$reverb_scheme" != "https" ]]; then
    echo "ERROR: REVERB_SCHEME in .env must be https when REVERB_HOST is set for a release build." >&2
    return 1
  fi
}

check_release_env .env || exit 1
if [[ "${LUVZY_CHECK_ENV_ONLY:-}" == "1" ]]; then
  exit 0
fi

# Flutter 3.32 generates a Java registrant for dev plugins, but its Gradle release
# configuration excludes those plugins. Keep production plugins registered while
# removing only dev-plugin entries from the ignored, generated release source.
"$flutter_bin" pub get
python3 - <<'PY'
import json
import re
from pathlib import Path

metadata = json.loads(Path('.flutter-plugins-dependencies').read_text())
dev_names = {
    plugin['name']
    for plugin in metadata['plugins']['android']
    if plugin.get('dev_dependency') is True
}
registrant = Path('android/app/src/main/java/io/flutter/plugins/GeneratedPluginRegistrant.java')
source = registrant.read_text()
block = re.compile(
    r'    try \{\n'
    r'      flutterEngine\.getPlugins\(\)\.add\(new [\w.]+\(\)\);\n'
    r'    \} catch \(Exception e\) \{\n'
    r'      Log\.e\(TAG, "Error registering plugin (?P<name>[^,]+), [^"]+", e\);\n'
    r'    \}\n'
)
found = {match.group('name') for match in block.finditer(source)}
if dev_names - found:
    raise SystemExit(f'Generated registrant is missing expected dev plugins: {sorted(dev_names - found)}')
cleaned = block.sub(lambda match: '' if match.group('name') in dev_names else match.group(0), source)
if any(f'Error registering plugin {name},' in cleaned for name in dev_names):
    raise SystemExit('Failed to remove all dev-plugin entries from release registrant')
registrant.write_text(cleaned)
print(f'Release registrant: excluded {len(dev_names)} dev plugin(s), kept {len(found - dev_names)} production plugin(s)')
PY

# Obfuscate Dart symbols; archive build/symbols privately (needed to decode crash stacks), never ship it.
# Per-ABI APKs: ship app-arm64-v8a-release.apk for modern phones and app-armeabi-v7a-release.apk for old 32-bit ones
# (app-x86_64-release.apk is for emulators and x86 Chromebooks). Split APKs carry ABI-offset versionCodes
# (v7a +1000, arm64 +2000), so keep shipping split APKs; a device on a split build cannot drop back to a universal APK.
"$flutter_bin" build apk --release --no-pub --obfuscate --split-debug-info=build/symbols --split-per-abi
