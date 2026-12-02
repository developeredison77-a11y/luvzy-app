#!/usr/bin/env bash
# Checks AGENTS.md code rules on Dart sources.
#
#   bash tool/check_rules.sh                 # all of lib/
#   bash tool/check_rules.sh lib/modules lib/shared lib/app.dart
#
# Exits 1 and lists every hit when a rule is broken. `// l10n-ignore` on a
# line exempts it from the UI-text check; it is allowed only for the LUVZY
# wordmark (lib/shared/widgets/app_header_base.dart).
set -uo pipefail

cd "$(dirname "$0")/.."

paths=("$@")
[ ${#paths[@]} -eq 0 ] && paths=(lib)

files=()
while IFS= read -r file; do
  case "$file" in
    */l10n/app_localizations*.dart | *.g.dart) continue ;;
  esac
  files+=("$file")
done < <(find "${paths[@]}" -type f -name '*.dart' 2>/dev/null | sort)

if [ ${#files[@]} -eq 0 ]; then
  echo "check_rules: no Dart files under: ${paths[*]}" >&2
  exit 2
fi

failures=0

# report <rule> <grep -nE pattern> [path filter regex] [exclude path regex]
report() {
  local rule="$1" pattern="$2" only="${3:-}" skip="${4:-}" hits=""
  for file in "${files[@]}"; do
    [ -n "$only" ] && ! [[ "$file" =~ $only ]] && continue
    [ -n "$skip" ] && [[ "$file" =~ $skip ]] && continue
    local found
    found=$(grep -nE "$pattern" "$file" | grep -v 'check_rules: allow' | sed "s|^|$file:|")
    [ -n "$found" ] && hits+="$found"$'\n'
  done
  if [ -n "$hits" ]; then
    failures=$((failures + 1))
    echo "✗ $rule"
    printf '%s' "$hits" | sed 's/^/    /'
  else
    echo "✓ $rule"
  fi
}

report 'No Riverpod, provider, http or shared_preferences imports' \
  "^import 'package:(flutter_riverpod|riverpod|hooks_riverpod|provider|http|shared_preferences)/"
report 'No HttpClient(' '\bHttpClient\('
report 'No SnackBar or ScaffoldMessenger' '\b(SnackBar|ScaffoldMessenger)\b'
report 'No Cubit, ChangeNotifier or ValueNotifier' \
  '\b(Cubit|ChangeNotifier|ValueNotifier)\b'
report 'Dio( only in lib/core/api/dio_api_client.dart' '\bDio\(' '' \
  'lib/core/api/dio_api_client\.dart$'
report 'No Mock/Fake/Demo identifiers in lib' \
  '\b(class|enum|mixin|extension|typedef)\s+_?(Mock|Fake|Demo)\w*|\b(Mock|Fake|Demo)[A-Z]\w*\(' \
  '(^|/)lib/'

# A copyWith declaration not marked @override (ThemeExtension requires one).
copy_hits=""
for file in "${files[@]}"; do
  found=$(awk -v f="$file" '
    /^[[:space:]]*[A-Za-z_<>?, ]+[[:space:]]+copyWith[[:space:]]*\(/ {
      if (prev !~ /@override/) print f ":" NR ":" $0
    }
    { if ($0 !~ /^[[:space:]]*(\/\/.*)?$/) prev = $0 }
  ' "$file")
  [ -n "$found" ] && copy_hits+="$found"$'\n'
done
if [ -n "$copy_hits" ]; then
  failures=$((failures + 1))
  echo '✗ No custom copyWith declarations'
  printf '%s' "$copy_hits" | sed 's/^/    /'
else
  echo '✓ No custom copyWith declarations'
fi

# Hard-coded UI text: a literal with letters (ignoring $interpolation) in
# Text(...) or a user-facing named argument.
ui_hits=""
for file in "${files[@]}"; do
  found=$(perl -ne '
    next if /l10n-ignore/;
    next if /^\s*(\/\/|import |export |part )/;
    while (/(?:\bText\(\s*|\b(?:label|labelText|hintText|helperText|errorText|tooltip|semanticLabel|semanticsLabel|title|message|text):\s*)(["\x27])((?:(?!\1).)*)\1/g) {
      my $s = $2;
      $s =~ s/\$\{[^}]*\}//g;
      $s =~ s/\$[A-Za-z_]\w*//g;
      if ($s =~ /[A-Za-z]{2,}/) { print "$ARGV:$.:$_"; last; }
    }
  ' "$file")
  [ -n "$found" ] && ui_hits+="$found"
done
if [ -n "$ui_hits" ]; then
  failures=$((failures + 1))
  echo '✗ No hard-coded UI text (use typed English copy)'
  printf '%s' "$ui_hits" | sed 's/^/    /'
else
  echo '✓ No hard-coded UI text (use typed English copy)'
fi

# `// l10n-ignore` only for the wordmark.
report '// l10n-ignore only for the LUVZY wordmark' 'l10n-ignore' '' \
  'lib/shared/widgets/app_header_base\.dart$'

# English sentences in blocs, data and domain (they carry codes, not text).
report 'No English text in bloc/data/domain' \
  "^[^/]*(['\"])[A-Z][a-z]+( [a-z']+){2,}[.!?]?\\1" \
  '/(bloc|data|domain)/'

if [ "$failures" -gt 0 ]; then
  echo "check_rules: $failures rule(s) broken."
  exit 1
fi
echo 'check_rules: all rules pass.'
