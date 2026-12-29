#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."
flutter_bin="${FLUTTER_BIN:-flutter}"

# Usage: tool/build_android_release.sh [aab|apk|both]   (default: both)
#   aab  - Play Store app bundle (build/app/outputs/bundle/release/app-release.aab)
#   apk  - split-per-abi APKs for direct distribution
build_target="${1:-both}"
case "$build_target" in
  aab | apk | both) ;;
  *)
    echo "ERROR: unknown build target '$build_target'. Use aab, apk or both." >&2
    exit 2
    ;;
esac

# Keys lib/core/config/app_env.dart reads. .env is bundled into the app as an asset,
# so any other key would ship inside the release build.
allowed_env_keys=" LUVZY_API_BASE_URL REVERB_APP_KEY REVERB_HOST REVERB_PORT REVERB_SCHEME REVERB_ORIGIN LUVZY_RAZORPAY_CHECKOUT LUVZY_SIDELOAD_TEST_BILLING LUVZY_USER_CHOICE_BILLING API_LOG "

# Fail fast on a release build that would ship insecure or missing config.
# Values are read without sourcing the file and are never printed.
check_release_env() {
  local env_file="${1:-.env}"
  if [[ ! -f "$env_file" ]]; then
    echo "ERROR: .env is missing. Create it with the production values before a release build." >&2
    return 1
  fi
  local api_base="" reverb_host="" reverb_scheme="" sideload="" razorpay="" user_choice="" raw_value="" seen="" line key value
  while IFS= read -r line || [[ -n "$line" ]]; do
    line="${line%$'\r'}"
    line="${line#"${line%%[![:space:]]*}"}"
    [[ -z "$line" || "$line" == \#* ]] && continue
    line="${line#export }"
    if [[ "$line" != *=* ]]; then
      echo "ERROR: .env has a line that is not a comment and has no '='; fix or remove it." >&2
      return 1
    fi
    key="${line%%=*}"
    value="${line#*=}"
    key="${key//[[:space:]]/}"
    if [[ -z "$key" ]]; then
      echo "ERROR: .env has a line with an empty key; fix or remove it." >&2
      return 1
    fi
    value="${value#"${value%%[![:space:]]*}"}"
    value="${value%"${value##*[![:space:]]}"}"
    raw_value="$value"
    if [[ "$value" == \"*\" || "$value" == \'*\' ]]; then
      value="${value:1:${#value}-2}"
    fi
    if [[ " $allowed_env_keys" != *" $key "* ]]; then
      # Name only, never the value.
      echo "ERROR: .env contains an unknown key '$key'; .env ships inside the app. Allowed keys: ${allowed_env_keys# }" >&2
      return 1
    fi
    case "$key" in
      LUVZY_API_BASE_URL | REVERB_HOST | REVERB_SCHEME | LUVZY_SIDELOAD_TEST_BILLING | LUVZY_RAZORPAY_CHECKOUT | LUVZY_USER_CHOICE_BILLING)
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
      LUVZY_RAZORPAY_CHECKOUT) razorpay="$raw_value" ;;
      LUVZY_USER_CHOICE_BILLING) user_choice="$raw_value" ;;
    esac
  done < "$env_file"
  if [[ "$api_base" != https://* ]]; then
    echo "ERROR: LUVZY_API_BASE_URL in .env must be set and start with https:// for a release build." >&2
    return 1
  fi
  # Covers the local hosts releaseApiBaseUrlProblem() in lib/core/config/app_env.dart rejects, plus 127.* and *.localhost.
  local api_host="${api_base#https://}"
  api_host="${api_host%%/*}"
  api_host="${api_host##*@}"
  if [[ "$api_host" == \[* ]]; then
    api_host="${api_host%%]*}]"
  else
    api_host="${api_host%%:*}"
  fi
  api_host="$(printf %s "$api_host" | tr "[:upper:]" "[:lower:]")"
  case "$api_host" in
    "" | localhost | *.localhost | 127.* | 10.0.2.2 | 0.0.0.0 | "[::1]")
      echo "ERROR: LUVZY_API_BASE_URL in .env points at a local host; a release build needs the public API host." >&2
      return 1
      ;;
  esac
  if [[ -n "$sideload" && "$sideload" != "false" ]]; then
    echo "ERROR: LUVZY_SIDELOAD_TEST_BILLING in .env must be empty or exactly false for a release build (test-only billing)." >&2
    return 1
  fi
  if [[ -n "$razorpay" && "$razorpay" != "false" ]]; then
    echo "ERROR: LUVZY_RAZORPAY_CHECKOUT in .env must be empty or exactly false for a release build (Razorpay Test Mode is sideloaded-debug only)." >&2
    return 1
  fi
  # Launch decision: Google Play Billing only. User choice billing would offer Razorpay next to Play.
  if [[ -n "$user_choice" && "$user_choice" != "false" ]]; then
    echo "ERROR: LUVZY_USER_CHOICE_BILLING in .env must be empty or exactly false for a release build (LUVZY sells coins in the Android app through Google Play Billing only; alternative billing is not allowed)." >&2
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
# The AAB is what Play needs. The per-ABI APKs are for direct distribution: app-arm64-v8a-release.apk for modern
# phones and app-armeabi-v7a-release.apk for old 32-bit ones (app-x86_64-release.apk is for emulators and x86
# Chromebooks). Split APKs carry ABI-offset versionCodes (v7a +1000, arm64 +2000), so keep shipping split APKs;
# a device on a split build cannot drop back to a universal APK.
release_flags=(--release --no-pub --obfuscate --split-debug-info=build/symbols)
if [[ "$build_target" == "aab" || "$build_target" == "both" ]]; then
  "$flutter_bin" build appbundle "${release_flags[@]}"
fi
if [[ "$build_target" == "apk" || "$build_target" == "both" ]]; then
  "$flutter_bin" build apk "${release_flags[@]}" --split-per-abi
fi
