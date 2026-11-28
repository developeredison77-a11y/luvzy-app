#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."
flutter_bin="${FLUTTER_BIN:-flutter}"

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

"$flutter_bin" build apk --release --no-pub
